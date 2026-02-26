"""WebRTC Transport Requestor server handler for python-matter-server.

This module initializes the WebRTC Transport Requestor server cluster on the
controller side. This is necessary because the Matter camera's WebRTC session
flow requires a bidirectional signaling path:

1. Controller → Camera: ProvideOffer/ProvideAnswer/ProvideICECandidates/EndSession
   (sent via WebRTCTransportProvider cluster 0x0553 on the camera)

2. Camera → Controller: Offer/Answer/ICECandidates/End
   (sent via WebRTCTransportRequestor cluster 0x0554 on the controller)

This module handles the second path by initializing a WebRTCTransportRequestor
server and forwarding the callbacks as events to connected clients (e.g., Home Assistant).

NOTE: This requires the Matter SDK to be built with chip_support_webrtc_python_bindings=true.
If the WebRTC bindings are not available, the handler will be a no-op stub.
"""

from __future__ import annotations

import asyncio
import logging
from typing import TYPE_CHECKING, Any

from ..common.models import EventType, WebRTCCallbackData

if TYPE_CHECKING:
    from .server import MatterServer

LOGGER = logging.getLogger(__name__)

# Try to import the WebRTC native bindings from the Matter SDK.
# These are only available when the SDK is built with:
#   chip_support_webrtc_python_bindings=true
try:
    from ctypes import string_at

    from matter.webrtc.library_handle import WebRTCRequestorNativeBindings

    HAS_WEBRTC_BINDINGS = True
except ImportError:
    HAS_WEBRTC_BINDINGS = False
    LOGGER.debug(
        "WebRTC native bindings not available. "
        "Camera WebRTC streaming via WebRTCTransportRequestor will not work. "
        "Rebuild the Matter SDK with chip_support_webrtc_python_bindings=true to enable."
    )


class WebRTCRequestorHandler:
    """Handles the WebRTC Transport Requestor server.

    This initializes the native WebRTCTransportRequestor server cluster
    on the controller side and forwards incoming commands from cameras
    as events to connected clients.

    If the WebRTC native bindings are not available, this acts as a no-op stub.
    """

    def __init__(self, server: MatterServer) -> None:
        """Initialize the WebRTC Requestor handler."""
        self._server = server
        self._loop: asyncio.AbstractEventLoop | None = None
        self._initialized = False
        self._native_handler: Any = None

    def initialize(self, loop: asyncio.AbstractEventLoop) -> None:
        """Initialize the WebRTC Requestor server.

        Must be called after the Matter stack is initialized.
        """
        self._loop = loop

        if not HAS_WEBRTC_BINDINGS:
            LOGGER.info(
                "WebRTC native bindings not available - "
                "WebRTCTransportRequestor server not initialized. "
                "Camera devices will NOT be able to send Answer/ICE callbacks."
            )
            return

        try:
            self._native_handler = _NativeWebRTCHandler(self)  # pylint: disable=possibly-used-before-assignment
            self._native_handler.init_webrtc_requestor_server()
            self._native_handler.set_webrtc_requestor_delegate_callbacks()
            self._initialized = True
            LOGGER.info("WebRTC Transport Requestor server initialized")
        except Exception:
            LOGGER.warning(
                "Failed to initialize WebRTC Transport Requestor server. "
                "Camera WebRTC streaming may not work.",
                exc_info=True,
            )

    def shutdown(self) -> None:
        """Shut down the WebRTC Requestor server."""
        if self._initialized and self._native_handler is not None:
            try:
                self._native_handler.shutdown_webrtc_requestor_server()
                LOGGER.info("WebRTC Transport Requestor server shut down")
            except Exception:
                LOGGER.warning(
                    "Error shutting down WebRTC Requestor server",
                    exc_info=True,
                )
            self._initialized = False
            self._native_handler = None

    def emit_event(self, callback_data: WebRTCCallbackData) -> None:
        """Emit a WebRTC callback event to all connected clients."""
        if self._loop is None:
            return
        self._loop.call_soon_threadsafe(
            self._server.signal_event,
            EventType.WEBRTC_CALLBACK,
            callback_data,
        )


# Module-level singleton reference for static callbacks
_INSTANCE: WebRTCRequestorHandler | None = None


def _get_instance() -> WebRTCRequestorHandler | None:
    """Get the singleton instance."""
    return _INSTANCE


def create_webrtc_handler(server: MatterServer) -> WebRTCRequestorHandler:
    """Create and register the WebRTC handler singleton."""
    global _INSTANCE  # noqa: PLW0603
    handler = WebRTCRequestorHandler(server)
    _INSTANCE = handler
    return handler


# Only define the native handler class if the WebRTC bindings are available
if HAS_WEBRTC_BINDINGS:

    class _NativeWebRTCHandler(WebRTCRequestorNativeBindings):  # type: ignore[misc]
        """Native WebRTC handler that inherits from WebRTCRequestorNativeBindings.

        The static callback methods are called from the Matter SDK thread when
        the camera sends commands to the controller's WebRTCTransportRequestor server.
        """

        def __init__(self, handler: WebRTCRequestorHandler) -> None:
            """Initialize."""
            super().__init__()
            self._handler = handler

        @staticmethod
        def handle_offer(session_id: int, offer_sdp: bytes) -> int:
            """Handle Offer command from camera."""
            LOGGER.debug("WebRTC Offer received for session %d", session_id)
            instance = _get_instance()
            if instance is None:
                return -1

            sdp = string_at(offer_sdp).decode("utf-8") if offer_sdp else ""
            instance.emit_event(
                WebRTCCallbackData(
                    event_type="offer",
                    webrtc_session_id=session_id,
                    data={"sdp": sdp},
                )
            )
            return 0

        @staticmethod
        def handle_answer(session_id: int, answer_sdp: bytes) -> int:
            """Handle Answer command from camera."""
            LOGGER.debug("WebRTC Answer received for session %d", session_id)
            instance = _get_instance()
            if instance is None:
                return -1

            sdp = string_at(answer_sdp).decode("utf-8") if answer_sdp else ""
            if not sdp:
                LOGGER.error("Empty SDP answer for session %d", session_id)
                return -1

            instance.emit_event(
                WebRTCCallbackData(
                    event_type="answer",
                    webrtc_session_id=session_id,
                    data={"sdp": sdp},
                )
            )
            return 0

        @staticmethod
        def handle_ice_candidates(
            session_id: int,
            ice_candidate_list: list,
            ice_candidate_size: int,
        ) -> int:
            """Handle ICECandidates command from camera."""
            LOGGER.debug(
                "WebRTC ICE candidates received for session %d (count: %d)",
                session_id,
                ice_candidate_size,
            )
            instance = _get_instance()
            if instance is None or ice_candidate_size <= 0:
                return -1

            candidates = []
            for i in range(ice_candidate_size):
                candidate = ice_candidate_list[i]
                candidates.append(
                    {
                        "candidate": (
                            string_at(candidate.candidate).decode("utf-8")
                            if candidate.candidate
                            else ""
                        ),
                        "sdpMid": (
                            string_at(candidate.sdpMid).decode("utf-8")
                            if candidate.sdpMid
                            else None
                        ),
                        "sdpMLineIndex": (
                            candidate.sdpMLineIndex
                            if candidate.sdpMLineIndex != -1
                            else None
                        ),
                    }
                )

            instance.emit_event(
                WebRTCCallbackData(
                    event_type="ice_candidates",
                    webrtc_session_id=session_id,
                    data={"ICECandidates": candidates},
                )
            )
            return 0

        @staticmethod
        def handle_end(session_id: int, reason: int) -> int:
            """Handle End command from camera."""
            LOGGER.debug(
                "WebRTC End received for session %d (reason: %d)",
                session_id,
                reason,
            )
            instance = _get_instance()
            if instance is None:
                return -1

            instance.emit_event(
                WebRTCCallbackData(
                    event_type="end",
                    webrtc_session_id=session_id,
                    data={"reason": reason},
                )
            )
            return 0
