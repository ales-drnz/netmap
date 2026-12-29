# Guide

Netmap has four pages: **Map**, **Devices**, **Activity** and **Network**. The menu beside them has the theme, the language and the version. A number on **Activity** counts the requests to join. This guide starts from the pages, then goes through the settings, what Netmap reads and what it keeps.

## <picture><img src="../imgs/figures/title_hub.svg" width="28" align="absmiddle" alt=""></picture> The map

<picture><source media="(prefers-color-scheme: dark)" srcset="../imgs/figures/big_dark.webp"><img src="../imgs/figures/big.webp" width="100%" alt="The map of a network with over two hundred devices: each one is a small shape without a name, in the lane of its state"></picture>

A line goes from the hub to a lane for each state. A lane starts with the count of its devices, and shows only when it has one. From top to bottom:

| Lane | Meaning |
| :--- | :--- |
| **Direct** | The hub reaches the device with no relay, over the local network or the internet |
| **Online** | The device is online, but Netmap cannot tell which way, because the local ZeroTier service did not say |
| **Through a relay** | There is no direct path |
| **No reply** | The hub has sent something in the last 30 seconds, and has received nothing for over 2 minutes |
| **Offline** | ZTNET says so. When ZTNET gives no status, not seen within the [online window](#settings) |
| **Inactive** | Offline for more than 7 days, or never seen |

The devices of a person sit together. Two or more share a band with their owner's name above it, and yours come first. Netmap knows which device is yours from the ZeroTier address you open the page with, and draws a ring around it.

The map fits the window. When there is no room for every name, the names of the inactive devices go first, and those of the devices through a relay or with no reply go last. Point at a device without a name to read it.

On the left the page says how you are connected, copies your address and has the [services](#services). The details of a device you open take their place. In a narrow window, such as a phone, everything is on one page, a device opens on a page of its own, and a button beside the hub shows all the devices as small shapes.

Every state has its shape, its icon and its word, so none depends on its colour alone. The page can be used with the keyboard and with a screen reader, and its contrast is tested against WCAG AA in both themes. It moves only when something changes, and not at all if your system asks for less motion.

In a wide window you can drag the map and zoom it with the wheel or with the buttons. Tab reaches the map, and then:

| Key | Action |
| :--- | :--- |
| Arrows | Go to the next device |
| Enter or Space | Open its details |
| + and − | Zoom |
| 0 | Show the whole map |
| Esc | Close the details |

---

## <picture><img src="../imgs/figures/title_devices.svg" width="28" align="absmiddle" alt=""></picture> Devices

The page has every device, grouped by person, with a search by name, person or address and a filter with its count for each state that a device is in. The details are the same as on the map:

- **First**, in plain words: the state, the typical speed, when it was last seen and the availability of the last 24 hours.
- **Technical details**: ZeroTier address, node ID, version, where it goes through, paths, last packet, how long it has been in the network, and the note and labels it has in ZTNET.
- **Latency over time**: the median, the 95th percentile and the week before.
- **Packets, 30 days**, when the [traffic metrics](#traffic-metrics) are on.
- **Recent events** of the device.

Netmap never calls a version outdated. It shows the newest one on the network beside it.

---

## <picture><img src="../imgs/figures/title_lan.svg" width="28" align="absmiddle" alt=""></picture> Network

<picture><source media="(prefers-color-scheme: dark)" srcset="../imgs/figures/stats_dark.webp"><img src="../imgs/figures/stats.webp" width="100%" alt="The whole Network page: the numbers of the network, configured, received and applied, the hub, the types of device, the versions, latency by device, availability, traffic and the devices through a relay"></picture>

The page is about the network as a whole: how many devices are online, the typical latency and how it compares with the week before, the availability and the drops of the last 24 hours. Then come the health of the hub, the types of device, the versions, the latency of each device, their availability, the traffic and the devices through a relay.

**Configured, received, applied** follows the DNS, the routes and the addresses from ZTNET to the hub, and shows where they stop:

<picture><img src="../imgs/figures/chain.svg" width="100%" alt="A table with example values: configured in ZTNET, received by the hub, applied on the hub. The DNS arrives, but the hub does not allow it. The first route is applied, the second was not received. The addresses are applied"></picture>

---

## <picture><img src="../imgs/figures/title_settings.svg" width="28" align="absmiddle" alt=""></picture> Settings

Netmap is set with environment variables. The first two are required, and without them it does not start.

| Variable | Default | Meaning |
| :--- | :--- | :--- |
| `ZTNET_API_TOKEN` | required | The API token of ZTNET. It stays on the server |
| `ZTNET_NETWORK_ID` | required | The 16-character ID of the network |
| `ZTNET_URL` | `http://ztnet:3000` | The address of ZTNET, from inside the Docker network |
| `HUB_NODE_NAME` | none | The name or the 10-character node ID of the member drawn at the centre, usually the host. Without it, the centre is the network itself |
| `SHOW_OFFLINE` | `true` | `false` hides the offline devices. They are not even sent to the browser |
| `POLL_SECONDS` | `20` | How often Netmap reads everything. At least 5 |
| `ONLINE_WINDOW_MINUTES` | `5` | A device seen within these minutes is online, when ZTNET gives no status |
| `SPIKE_MS` | `150` | A latency above this, and above three times the recent median, is a spike |
| `SERVICES_FILE` | `services.json` beside the server | The file of the [services](#services) |
| `QUICK_LINKS` | none | Services without a file: `Name=URL,Name=URL` |
| `ZT_SERVICE_URL` | `http://127.0.0.1:9993` | The local ZeroTier service |
| `ZT_AUTHTOKEN` | none | The token of the ZeroTier service, if the volume is not mounted. It wins over the file |
| `ZT_AUTHTOKEN_FILE` | `/var/lib/zerotier-one/authtoken.secret` | The file the token is read from |
| `NETMAP_UID` | `1000` | The user Netmap becomes after it has read the token |
| `NETMAP_GID` | `1000` | The group, in the same way |
| `NETMAP_KEEP_ROOT` | none | `1` stays root |
| `HISTORY_FILE` | `/data/history.json` | Where the [history](#history) is saved |
| `SAVE_SECONDS` | `120` | How often it is saved. At least 30 |
| `PORT` | `8082` | The port, inside the network of the ZeroTier container |
| `BIND_HOST` | `0.0.0.0` | The address Netmap listens on |

### The ZeroTier token

The token is read from the mounted volume. ZeroTier lets only root read it, so Netmap starts as root, reads the token, makes the history folder its own and becomes user 1000 before it serves anything. Do not set `user:` in the compose file, or the token cannot be read.

If the volume cannot be mounted, print the token and pass it in `ZT_AUTHTOKEN`:

```sh
docker exec zerotier cat /var/lib/zerotier-one/authtoken.secret
```

If ZeroTier is not at `127.0.0.1:9993` for Netmap, set `ZT_SERVICE_URL` too. When the token or the service is missing, the log says which, and what to do.

---

## <picture><img src="../imgs/figures/title_apps.svg" width="28" align="absmiddle" alt=""></picture> Services

The services show beside the map, and a tap opens them. Mount a `services.json` at `/app/services.json`. There is a [file to start from](../services.example.json):

```json
[
  {
    "name": "Jellyfin",
    "url": "http://10.147.17.10:8096",
    "description": "Movies and shows",
    "app": "Jellyfin for iOS, Android and TV",
    "host": "nas",
    "color": "#aa5cc3"
  }
]
```

Only `name` and `url` are required. `app` tells people what to connect with, and `host` is a note of where the service runs, which no page shows. An entry of the file replaces the one with the same name in `QUICK_LINKS`.

At every poll the server opens a TCP connection to each configured address, and to nothing else, and waits up to 2 seconds. So the page says whether a service **answers**, and since when it does not. It cannot say whether the service works for you.

**Icons.** The server finds the icon of each service and serves it from Netmap, so the browser never contacts the service for it. It reads the icon that the page of the service declares (`<link rel="icon">` or `apple-touch-icon`), or `/favicon.ico`:

- It stays on the configured address: same scheme, host and port, with up to 3 redirects inside it.
- It takes PNG, ICO, JPEG, GIF and WebP up to 256 KB, and no SVG.
- It looks once a day for each service, or after an hour if it found nothing.

Without an icon, the page shows the initial of the service in its `color`. To choose the icon yourself add `"icon"`, with an `http` or `https` URL, or with an image file beside `services.json`, such as `"icons/jellyfin.png"`.

---

## <picture><img src="../imgs/figures/title_label.svg" width="28" align="absmiddle" alt=""></picture> Naming devices

The owner and the type of a device come from its name in ZTNET. The form is `person-type`, with a qualifier if you need one, all lowercase: `alice-pc`, `alice-phone-work`, `bob-tablet`, `home-tv`, `carol-pc-2`.

The type can be anywhere in the name, so `PC-Dave` and `LAPTOP-Erin` work too. The owner is the first part that is neither a type nor a qualifier. Digits at its end do not count, so `carol2-pc` joins `carol`.

| Type | Words |
| :--- | :--- |
| PC | pc, desktop, computer, workstation, imac, fisso |
| Laptop | laptop, notebook, macbook, portatile |
| Phone | phone, iphone, android, smartphone, pixel, galaxy, redmi, oneplus, tel, telefono |
| Tablet | tablet, ipad |
| TV | tv, chromecast, firestick, appletv, shield, mediacenter, televisore |
| Server | server, nas, controller, pi, raspberry, raspberrypi, vm, proxmox, homelab |
| Console | console, playstation, ps3, ps4, ps5, xbox, switch, wii, steamdeck |
| Other | iot, cam, camera, printer, sensor, esp, stampante, domotica |

The qualifiers are old, new, work, gaming, studio, backup and main, and the Italian vecchio, nuovo and lavoro.

---

## <picture><img src="../imgs/figures/title_dns.svg" width="28" align="absmiddle" alt=""></picture> What Netmap reads

**From ZTNET**, two requests a poll: the members, with their name, addresses, authorisation, last seen, notes and labels, and the configuration of the network, with its routes, DNS, address pools, MTU and whether it is private. If ZTNET does not answer, every page keeps the last data and says how old it is, and the lines of the map are dashed.

**From the local ZeroTier service**, `/peer`, `/status`, `/network` and `/metrics`:

- **Latency and path**: over the local network, over the internet or through a relay. The REST API of ZTNET does not say which, so without the local service the devices are only online or offline.
- **Version** of each client.
- **Devices with no reply**: the hub keeps sending, and hears nothing back.
- **Paths**: how many are active, how many are broken, and whether they use IPv4 or IPv6.
- **Health of the service**: a TCP fallback in progress, a forced TCP relay, port mapping turned off.
- **What reached the hub**: the network as the hub received it, to compare with the configuration.

The roots of ZeroTier (`PLANET` and `MOON`) are not devices, and are left out.

### Traffic metrics

ZeroTier counts packets for each device, not bytes, so Netmap shows packets. Bytes exist for the whole node, split between UDP and TCP. Traffic over TCP has given up on the direct path, so its share tells how healthy the network is.

The metrics are on by default in ZeroTier 1.14 to 1.16.0. In other versions, turn them on in `/var/lib/zerotier-one/local.conf` of the ZeroTier container:

```json
{ "settings": { "enableMetrics": true } }
```

Then restart ZeroTier, and Netmap after it: once it finds no metrics, Netmap stops asking until it starts again.

The counters of ZeroTier start from zero when it restarts. Netmap adds up what each day brings, so the charts of 30 days fill from the day you turn the metrics on.

---

## <picture><img src="../imgs/figures/title_history.svg" width="28" align="absmiddle" alt=""></picture> History

<picture><img src="../imgs/figures/history.svg" width="100%" alt="Five kinds of history on a time axis from 1 minute to 30 days, each bar from one cell to the whole span: 90 latency samples for half an hour, availability in 60 slots of 24 minutes, service checks in 24 slots of an hour, latency and traffic by day for 30 days. The last 40 events stay"></picture>

The history lives in memory. It is saved to `HISTORY_FILE` every 120 seconds and when the container stops, to a second file that then takes the place of the first, so a crash halfway leaves the old one whole. If the folder is not writable, the history stays in memory, and starts again at each restart.

The latency of today and yesterday is compared with the 7 days before them, once each side has 20 samples.

The history of a device removed from ZTNET is forgotten after 30 days.

Until the history fills up, the empty slots stay empty. The page never shows data it does not have.

### Events

Netmap compares each poll with the one before it, and the Activity page lists what changed, by day, with a filter for each kind:

| Event | When |
| :--- | :--- |
| Offline, back online | The device left or came back |
| Through a relay, direct again | The way it is reached changed |
| High latency | The latency went above `SPIKE_MS` and above three times the recent median. A spike is listed once, when it starts |
| Asking to join | A new member waits to be authorised. Netmap never authorises anyone: you do it in ZTNET |
| Dropped together | Three or more devices went offline in the same poll. That is one problem, usually the connection of the hub, so it is one event |

Requests to join are not mixed with the devices. They stay under the filters for as long as they wait.

---

## <picture><img src="../imgs/figures/title_lock.svg" width="28" align="absmiddle" alt=""></picture> Privacy

Every member of the network can open the page, so:

- The **tokens** of ZTNET and ZeroTier stay on the server. The browser talks to Netmap only.
- The **public addresses** of the devices and of the hub (`paths[].address` and `surfaceAddresses`) are never sent to the browser, because they reveal where someone connects from. The server uses those of the devices to tell the local network from the internet.
- The page is **read-only**. No action in it changes the network.

Every member does see the names and the ZeroTier addresses of the other authorised members, their notes and labels, and the requests to join.

---

## Licenses

Netmap is under the BSD 3-Clause license, in [LICENSE](../LICENSE). It bundles:

- Roboto Flex and Roboto Mono, under the SIL Open Font License 1.1. The texts are in [`app/assets/fonts`](../app/assets/fonts).
- Material Symbols, under the Apache License 2.0.
- Flutter and its packages, each under its own license. The built app lists them in `assets/NOTICES`.
