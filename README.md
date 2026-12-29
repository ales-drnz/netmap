<picture><img src="imgs/figures/banner.svg" width="100%" alt="Netmap. A live map and dashboard for your ZeroTier network."></picture>

<p>
<a href="https://github.com/ales-drnz/netmap/releases/latest"><picture><img src="imgs/figures/badge_release.svg" width="111" alt="release 0.2.0"></picture></a>
<a href="https://flutter.dev"><picture><img src="imgs/figures/badge_engine.svg" width="104" alt="Flutter 3.50"></picture></a>
<a href="#install"><picture><img src="imgs/figures/badge_docker.svg" width="82" alt="Docker"></picture></a>
<a href="LICENSE"><picture><img src="imgs/figures/badge_license.svg" width="120" alt="BSD-3-Clause"></picture></a>
<a href="https://github.com/ales-drnz/netmap"><picture><img src="imgs/figures/badge_stars.svg" width="64" alt="Star"></picture></a>
<a href="https://discord.gg/g2Qf4Mq9MP"><picture><img src="imgs/figures/badge_discord.svg" width="86" alt="Discord"></picture></a>
<a href="https://www.patreon.com/cw/ales_drnz"><picture><img src="imgs/figures/badge_patreon.svg" width="86" alt="Patreon"></picture></a>
<a href="https://www.buymeacoffee.com/ales.drnz"><picture><img src="imgs/figures/badge_coffee.svg" width="136" alt="Buy Me a Coffee"></picture></a>
</p>

A web page for the members of a private ZeroTier network managed with [ZTNET](https://ztnet.network). It shows who is connected, how, and how well, and the services you can reach inside the network. It only reads: nothing on the page changes the network.

<p><a href="#install"><picture><img src="imgs/figures/link_install.svg" width="107" alt="Install"></picture></a><a href="doc/guide.md"><picture><img src="imgs/figures/link_guide.svg" width="107" alt="Guide"></picture></a><a href="CHANGELOG.md"><picture><img src="imgs/figures/link_changelog.svg" width="140" alt="Changelog"></picture></a></p>

<picture><source media="(prefers-color-scheme: dark)" srcset="imgs/figures/dark.webp"><img src="imgs/figures/overview.webp" width="100%" alt="The map: the hub, joined to a lane for each state, with its count and its devices. On the left how you are connected, your address and the services"></picture>

---

## Features

<table>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_1.svg" width="28" align="absmiddle" alt=""></picture> A map of the network</h3>
<p><picture><img src="imgs/figures/feature_1.svg" width="100%" alt="The map of a small network, with example devices: the hub on the left, joined to one lane for each state. Four devices are direct, two go through a relay and one of them is you, one gives no reply, four are offline and one has been inactive for over 7 days"></picture></p>
<p>A lane for each state, with the devices of a person side by side and a ring around yours.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_2.svg" width="28" align="absmiddle" alt=""></picture> Direct, or through a relay</h3>
<p><picture><img src="imgs/figures/feature_2.svg" width="100%" alt="Four paths from the hub, with example values: one over the local network at 3 ms, one over the internet at 64 ms, one through a relay, which has no latency to show, and one where the hub sends but has heard nothing for 2 minutes, so the device gives no reply"></picture></p>
<p>You see which way each device is reached, how fast, and which one has stopped answering.</p>
</td>
</tr>
<tr></tr>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_3.svg" width="28" align="absmiddle" alt=""></picture> Plain words first</h3>
<p><picture><img src="imgs/figures/feature_3.svg" width="100%" alt="The page of a device, with example values: alice-pc, direct, Alice’s computer. Its typical speed is 46 ms, it was seen now and was available for 96.4% of the last 24 hours. The technical details follow: address, version, where it goes through and paths"></picture></p>
<p>The state, the speed and the last contact come first, then addresses, versions and paths.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_4.svg" width="28" align="absmiddle" alt=""></picture> 24 hours at a glance</h3>
<p><picture><img src="imgs/figures/feature_4.svg" width="100%" alt="The last 24 hours of four example devices, as strips of 60 slots of 24 minutes: darker is more online, home-tv was off for four slots, new-laptop has no data before it joined. Below, the last 90 latency samples of alice-pc: a median of 46 ms, from 49 the week before"></picture></p>
<p>Each device has its last day in a strip, and its latency beside that of the week before.</p>
</td>
</tr>
<tr></tr>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_5.svg" width="28" align="absmiddle" alt=""></picture> What changed</h3>
<p><picture><img src="imgs/figures/feature_5.svg" width="100%" alt="Five example events, newest first. Three devices that dropped together are one event. Then a latency of 283 ms where the median is 36, a console that now goes through a relay, a laptop back online, and a new device that asks to join, to be authorised in ZTNET"></picture></p>
<p>Drops, returns, path changes, latency spikes and requests to join. Devices that drop together make one event.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_6.svg" width="28" align="absmiddle" alt=""></picture> Private where it matters</h3>
<p><picture><img src="imgs/figures/feature_6.svg" width="100%" alt="What the server reads, and what the browser gets of it. Of the tokens and of the public address of the hub, nothing. Of the public address of a device, only that it is direct and over IPv4. Names, ZeroTier addresses, latency and versions pass as they are"></picture></p>
<p>Every member can open the page, so tokens and public addresses stay on the server.</p>
</td>
</tr>
</table>

---

## Install

Netmap runs in Docker, beside ZeroTier and ZTNET. It shares the network of the ZeroTier container, so you reach it from inside your ZeroTier network, and no port is published on the host. Add it to the compose file of the other two:

```yaml
services:
  netmap:
    image: ghcr.io/ales-drnz/netmap:latest   # or :0.2 for 0.2.x, or :0.2.0
    container_name: netmap
    restart: always
    network_mode: service:zerotier
    depends_on:
      - zerotier
      - ztnet
    volumes:
      - zerotier:/var/lib/zerotier-one:ro   # latency, client version, path type
      - netmap_data:/data                   # history: uptime and charts survive restarts
    environment:
      - ZTNET_URL=http://ztnet:3000
      - ZTNET_API_TOKEN=your-ztnet-api-token
      - ZTNET_NETWORK_ID=your-16-char-network-id
      - HUB_NODE_NAME=nas                   # the member drawn at the centre of the map

volumes:
  netmap_data:
```

Create the API token in ZTNET, under *Account → API*. The network ID is the 16-character code on the page of the network. Then open `http://<zerotier-ip-of-the-host>:8082` from any device in the network.

| Part&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; | What it needs |
| :--- | :--- |
| <picture><img src="imgs/figures/os_ztnet.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;ZTNET | Its REST API and a token. The members and the configuration come from here |
| <picture><img src="imgs/figures/os_zerotier.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;ZeroTier | Its data volume, mounted read-only. Latency, paths and versions come from here. Without it the map still works, but cannot tell direct from relayed |
| <picture><img src="imgs/figures/os_docker.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;Docker | `amd64` or `arm64`. Or Node.js 22 or newer, [without Docker](doc/building.md#run-without-docker) |
| <picture><img src="imgs/figures/os_web.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;Browser | WebAssembly where the browser has it, JavaScript elsewhere. Nothing is loaded from the internet |

The [guide](doc/guide.md#settings) has every setting, and what to do when [ZeroTier runs elsewhere](doc/guide.md#the-zerotier-token). To try Netmap without a network, [start it with demo data](doc/building.md#try-it-with-demo-data).

---

## A look inside

### <picture><img src="imgs/figures/title_hub.svg" width="28" align="absmiddle" alt=""></picture> A device on the map

<picture><source media="(prefers-color-scheme: dark)" srcset="imgs/figures/map_dark.webp"><img src="imgs/figures/map.webp" width="100%" alt="The map with a device open on the left: no reply, 50 ms typical, seen now, 96.3% available, then its last 24 hours and its latency over time"></picture>

Tap a device and its details open beside the map. This one is online in ZTNET, but has stopped answering the hub.

### <picture><img src="imgs/figures/title_devices.svg" width="28" align="absmiddle" alt=""></picture> Devices

<picture><source media="(prefers-color-scheme: dark)" srcset="imgs/figures/devices_dark.webp"><img src="imgs/figures/devices.webp" width="100%" alt="The Devices page: a search field, a filter with its count for each state, the devices grouped by person, and the details of the chosen one"></picture>

Every device, grouped by person. Search by name, person or address, or keep one state only.

### <picture><img src="imgs/figures/title_lan.svg" width="28" align="absmiddle" alt=""></picture> Network

<picture><source media="(prefers-color-scheme: dark)" srcset="imgs/figures/network_dark.webp"><img src="imgs/figures/network.webp" width="100%" alt="The Network page: on the left the devices online, the typical latency, the availability and the drops. On the right what is configured, received and applied, the ZeroTier service of the hub, the types of device and their versions"></picture>

The numbers of the whole network, and the DNS, routes and addresses followed from ZTNET to the hub, so you see where they stop.

### <picture><img src="imgs/figures/title_mobile.svg" width="28" align="absmiddle" alt=""></picture> On a phone, and in the dark

<table>
<tr>
<td width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="imgs/figures/phone_dark.webp"><img src="imgs/figures/phone.webp" width="100%" alt="The map on a phone: how you are connected and the services, then the hub with its lanes going down"></picture></td>
<td width="75%"><picture><img src="imgs/figures/dark.webp" width="100%" alt="The map in the dark theme"></picture></td>
</tr>
</table>

On a phone the lanes go down from the hub. The theme is light, dark or the one of the system, and the page is in English and Italian.

---

## How it works

<picture><img src="imgs/figures/architecture.svg" width="100%" alt="Every 20 seconds Netmap reads ZTNET, the local ZeroTier service and your services, records what changed, and sends one snapshot to every open page over Server-Sent Events. The history is saved every 120 seconds. No port is published on the host, and no token or public address leaves the server"></picture>

One poll serves every open page, however many there are. The page talks to Netmap only.

---

## Documentation

- [Guide](doc/guide.md): settings, services, device names, what Netmap reads, what it keeps and what it never sends
- [Building from source](doc/building.md): demo data, commands, layout of the code and releases
- [CHANGELOG](CHANGELOG.md)

---

## License

BSD-3-Clause ([LICENSE](LICENSE)). The app bundles fonts and packages under their own licenses. The [guide](doc/guide.md#licenses) lists them.

ZeroTier and ZTNET belong to their respective owners. Netmap is not affiliated with them.

If you like the app, you can support the work on [Patreon](https://www.patreon.com/cw/ales_drnz) or [Buy Me a Coffee](https://www.buymeacoffee.com/ales.drnz).

<p><a href="https://ales-drnz.com"><picture><img src="imgs/figures/foot_author.svg" width="50%" alt="Alessandro Di Ronza"></picture></a><a href="https://claude.com/claude-code"><picture><img src="imgs/figures/foot_claude.svg" width="50%" alt="Made with Claude"></picture></a></p>
