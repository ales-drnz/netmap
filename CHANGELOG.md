## [0.1.1] - 28-12-2026

**Fixed**
- The Network page no longer shows the address of the hub as a fault when it was received and applied.

## [0.1.0] - 22-11-2026

**Added**
- First release, as a Docker image for `amd64` and `arm64`.
- A live map with the hub, a lane for each state and the devices of a person side by side.
- A panel that says how you are connected, copies your address and lists the services of the network.
- The details of a device: its state, 24 hours of availability, addresses, version, paths and latency against the week before.
- The Devices, Activity and Network pages.
- Members and configuration come from ZTNET, and latency, paths and health from the local ZeroTier service.
- The page updates by itself after each poll.
- Checks of your services, 24 hours of history and the events are kept across restarts.
- The icons of the services come through Netmap, so the browser never contacts the services for them.
- Nothing on the page changes the network, and the tokens never reach the browser.
- English and Italian, with a light, a dark and a system theme.
- A layout for phones, and support for the keyboard and screen readers.
