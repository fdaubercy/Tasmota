Range Extender: allow Ethernet as the uplink on ESP32

## Description:

On ESP32 built with `USE_ETHERNET`, the Range Extender AP now also starts when Ethernet is the only connection. Until now it waited for a connected WiFi station.

This follows discussion #25280. This PR only adds the automatic switch to Ethernet. I would add the `Rgx` command that disables it in a second PR: tell me if you would rather have it here, and where you would like that setting to be stored.

What changes (2 files, no new setting or command):
- The uplink is the station when it is connected, otherwise Ethernet when it has a link and an IPv4 address. The link is checked because a static address is there even without a cable: on my board the AP then started with no cable plugged in, which led to a restart loop in my setup.
- The AP setup also runs when the WiFi mode is `WIFI_OFF`.
- The DNS server given to AP clients and the `RgxPort` address come from the uplink. A connected station has priority.
- With WiFi off, the AP network interface does not exist yet, so it is now created before the DNS is set. Without this, the first client got the AP address as its DNS server.
- `support_wifi.ino`: `WifiBegin()` also keeps the AP when it runs alone (`WIFI_AP`). This PR makes that state possible, and turning the station on then tore the AP down and restarted the board.
- The existing test that restarts the board when the mode is not `WIFI_AP_STA` still looks at the station only, to avoid a restart loop.
- Header comment.

Behaviour change with both a station and Ethernet configured: the AP can now be set up from Ethernet before the station connects. I saw this at one boot: the AP started just before the station got its address, and the station then connected without a restart. In that case the DNS server comes from Ethernet. This part is read in the code: both links were on the same network, so the test could not tell the two apart. Without Ethernet I expect no change. This comes from reading the diff and was not tested on hardware.

**How it was checked, on hardware** (ESP32-S3 with W5500, core 3.3.12, Platform 2026.11.51; an ESP8266 board as the AP client). The firmware was built from my fork. Among the network source files I compared, it differs from this branch by one extra block of my fork in `rngxSetup()` (for an IPv6 main DNS server; its log message did not appear in the logs I captured) and by the header comment added since. My own Berry scripts were active in some tests.

<details><summary>Tests</summary>

- Ethernet only, station off: the AP starts (WPA2); the client gets the Ethernet DNS server, gets NTP time and connects to the MQTT broker through NAPT.
- `RgxPort`: a mapping on the Ethernet address reaches the client's web page from the LAN.
- Cable unplugged for 8 s, then 26 s: no restart, and the client stays on the AP.
- Cable unplugged for 3 min, with my script turning the station on after 60 s: no restart loop, the client stayed on the AP and its traffic resumed through WiFi. When the cable came back, my script restarted the board once, on purpose.
- Station and Ethernet both up, at boot or with the station turned on later: no restart.

</details>

Compile tested only: ESP32-P4 (I mentioned it in #25280, it has not run on hardware yet), ESP32 with Range Extender and Ethernet, ESP32 without Ethernet, ESP8266 with Range Extender. The PR adds no warning. The two I saw on the changed files come from existing code: the `#warning` in `xdrv_58_range_extender.ino` and, on ESP8266, a parentheses warning in `support_wifi.ino`.

## With Ethernet as the uplink, turn the station off (`Wifi 0`)

If the station stays on and cannot reach its network, the existing station handling gets in the way of the AP. On ESP32 with Ethernet enabled, `Wifi 0` is kept across restarts (except when the boot loop protection turns WiFi back on).

<details><summary>What I measured and what I only read</summary>

- `WifiConfig 4` (default): the client could not join the AP reliably while the station was retrying. 3 of 6 forced reconnections succeeded, against 6 of 6 with `Wifi 0`. No portal and no restart in two windows of 3 to 5 minutes. The existing restart after 100 failed attempts should come after about 25 minutes (my estimate, not seen). One ESP8266 client; I did not measure a client already connected before the retries, nor the cause.
- `WifiConfig 2`: about 30 s after boot, the WiFi manager replaces the Range Extender AP with an open AP named after the device, and the board restarts about every 3.5 minutes.
- No SSID configured (read in the code, not tested): with the station left on, the WiFi manager starts and does not close by itself, and the Range Extender AP is either replaced by the open AP of the WiFi manager or never set up. With `Wifi 0`, `WifiCheck()` is not called, so the WiFi manager does not start by itself.

</details>

**Question:** would you like a safeguard for this in the code, for example stopping the station and the WiFi manager while the Range Extender runs on Ethernet? That amounts to an automatic `Wifi 0`. It would drop the WiFi fallback and overlap with the command planned for the second PR, so I left it out.

## Known limitation: station and Ethernet up at the same time

This PR does not choose the interface used by the AP clients' traffic. It enables NAPT on the AP and leaves routing to lwIP.

- Tested with the station and Ethernet on the same subnet: client traffic to a host on that subnet left through the WiFi station although Ethernet was up.
- Read in the ESP-IDF 5.5 sources, not tested: for a destination on a connected subnet, `ip4_route()` returns the first matching interface in lwIP's list, so route priority plays no part. Any other destination uses the default interface, chosen by route priority (WiFi station 100, first Ethernet interface 50), so I expect that traffic to leave through the station too.
- Read in the code of this PR, not tested with two different networks: the DNS server given to AP clients is read when the AP is set up, from the station if it is connected then, otherwise from Ethernet. `RgxPort` maps on the station address if the station is connected when the command runs, otherwise on the Ethernet address. A later link change does not update them.

Correction to what I wrote in #25280: I explained the traffic through the station by the route priorities. On a subnet shared by both links, priority plays no part; it only picks the default interface. A comment there suggested `esp_netif_set_default_netif()`: by the same reading, it would not change the traffic I measured.

## Seen but not changed here

`RgxPort`: only the first mapping to a given destination works. Later mappings to the same destination answer `OK`, but no connection can be established. It also happens with the station address, and this PR does not touch `ip_portmap_add()`, so I believe it is not new. I did not test a firmware without this PR and did not look for the cause.

**Related issue (if applicable):** none (discussion #25280)

## Checklist:
  - [x] The pull request is done against the latest development branch
  - [x] Only relevant files were touched
  - [x] Only one feature/fix was added per PR and the code change compiles without warnings
  - [ ] The code change is tested and works with Tasmota core ESP8266 V.2.7.8
  - [x] The code change is tested and works with Tasmota core ESP32 V.3.3.12-3 from Platform 2026.11.51
  - [x] I accept the [CLA](https://github.com/arendst/Tasmota/blob/development/CONTRIBUTING.md#contributor-license-agreement-cla).

_NOTE: The code change must pass CI tests. **Your PR cannot be merged unless tests pass**_

🤖 Generated with [Claude Code](https://claude.com/claude-code)
