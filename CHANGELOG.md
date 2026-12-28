## [0.2.0] - 28-12-2026

**Added**
- Inactive devices have a filter of their own, and every filter shows its count.
- A number on Activity counts the requests to join.
- Every page says when its data is old, and how old it is.
- Hovering over a device without a name on the map shows its name.
- On a phone, a button shows all the devices of the map as small shapes.

**Changed**
- A new look on every page, with a shape as well as a colour for each state.
- A new icon.
- A new map, with larger devices, a count on each lane and a layout that fits the window.
- The map stays still when you open a device.
- On a phone the map is part of a page that scrolls, and no longer zooms with two fingers.
- A quieter colour for the devices that go through a relay.
- Theme and language are one tap away in the menu.
- Short movements show what changes, and stay off when your system asks for reduced motion.
- The first visit downloads about half as much, or a third over HTTPS, and the next ones almost nothing.
- The history of a device removed from ZTNET is forgotten after 30 days.

**Fixed**
- The Network page no longer shows the address of the hub as a fault when it was received and applied.
- A network without a DNS is no longer shown as a fault.
- Latency and availability no longer count the same moment twice when ZTNET is slow to answer.
- An open page comes back by itself when Netmap restarts behind a proxy.
- The open pages keep their data while Netmap restarts.
- The page recognises your device even when it does not at the first try.
- The browser's shortcuts for zoom, back and forward work on the map too.
- Going back to Activity finds the filter you had chosen.
- The day after the clocks change, the events of the day before are under Yesterday.
- A wrong clock no longer deletes the history of latency and traffic.
- A long IPv6 address leaves room for the name of the device.
- The paths of a device say only what is known.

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
