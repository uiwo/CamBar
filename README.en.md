# CamBar

[简体中文](README.md) · English

**Your local camera, one click away from your Mac menu bar.**

CamBar is a small macOS utility for checking a camera on your local network, whether you want to see the front door or check on a pet. Click the menu bar icon to open the live view; close the preview to stop pulling the stream. Switch between high-quality and lower-bandwidth streams, and use the arrow keys to move compatible pan/tilt cameras.

**Apple silicon Mac · macOS 14 or later · direct LAN connection**

![CamBar menu bar and door camera demonstration](assets/cambar-door.png)

[Download the latest macOS release](https://github.com/uiwo/CamBar/releases/latest) · [Build from source](macos/README.md)

Download the ARM64 ZIP, extract it and open CamBar.app. The initial release is ad-hoc signed and has not been notarized by Apple. You can also build it yourself using the developer guide.

## First, test your camera with VLC

RTSP is a protocol that lets a compatible camera provide a live video stream to a player. Confirm that VLC can display your camera before configuring CamBar.

1. **Find your exact model.** Check the label or device information in the manufacturer's app. Look up official documentation to confirm whether RTSP is available, how to enable it, and which stream paths it uses. Check the hardware and firmware versions if available.
2. **Set up local access.** Follow your manufacturer's instructions to enable RTSP or create a dedicated local camera account. On supported Tapo cameras, for example, go to Device Settings → Advanced Settings → Camera Account. Find the camera's local IP address in the device information or your router's client list. [Tapo official guide](https://www.tp-link.com/zh-cn/support/faq/2680/)
3. **Test in VLC.** Connect the Mac and the camera to the same local network. In [VLC](https://www.videolan.org/vlc/), press Command-N and enter the stream address documented by the manufacturer, for example `rtsp://192.0.2.10:554/stream1`. Replace the example IP with your camera's actual LAN IP. If VLC requests credentials, enter the camera's local account. A live picture confirms the stream works.
4. **Open CamBar.** Enter the camera IP, local username and password, and choose Connect and Play. If macOS asks for local-network permission, allow it. Next time, click the camera menu bar icon to see the feed; right-click to change settings.

### Compatibility

The current release shows one camera at a time. It uses RTSP over TCP on port 554, with `/stream1` for high quality and `/stream2` for lower bandwidth. Other port numbers or stream paths require [a small source-code adjustment](macos/README.md). Not every RTSP camera will therefore work out of the box. Pan/tilt control requires a compatible ONVIF interface and camera, and can be tested separately.

Use cameras you own or have permission to access. Keep camera ports on your private network, and never publish camera passwords or real stream URLs containing credentials.

### Not sure whether your camera supports RTSP?

Copy this prompt into your preferred AI assistant. Replace the placeholders with your actual model and firmware information, but keep passwords private.

> My camera model is [brand and full model], hardware version [if known], firmware version [if known]. Please check official manufacturer documentation first. Does this exact model support local RTSP? Explain where to enable it, whether I need a local camera account, and the main-stream and sub-stream URL formats. Use a placeholder IP address, explain how to test with VLC on macOS, and include links to the official instructions. Clearly identify anything you cannot verify or that depends on firmware. Do not ask for real credentials or suggest exposing the camera to the internet.

## Move compatible cameras

Hold an arrow key in the live view, or use the PTZ control to open the directional pad. Release the control to stop movement.

| Before moving | After moving right |
| --- | --- |
| ![Cat centered by the window](assets/cambar-preview.png) | ![The camera has turned right](assets/cambar-ptz.png) |

## Ideas for future versions

- Quickly switch between cameras, such as the entryway and living room.
- View two or four cameras at the same time.
- Explore secure remote viewing via a private server, keeping the camera ports inside the LAN.
- Repurpose older Android tablets and TVs as dedicated local camera displays. This is a future project direction, not part of the current macOS release.

The [developer guide](macos/README.md) describes the Swift/AppKit interface, VLCKit playback and ONVIF controls, with ideas for adapting CamBar to other cameras.

If you try CamBar, feedback about a tested camera model and firmware, macOS version, playback and PTZ compatibility is welcome in [GitHub Issues](https://github.com/uiwo/CamBar/issues). Please omit credentials and private video footage.
