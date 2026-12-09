To be more concrete, in case it helps to decide: I have a first implementation of an ESP32 running as a TasMesh node, prepared locally and not published. It has not been tested on boards yet.

It reuses the ESP8266 node code as it is (reception, resend queue, broker supervision every second), so the change stays small: about 100 lines touched in `xdrv_57_9_tasmesh.ino` and `xdrv_57_1_tasmesh_support.ino`, no new file, and one line of `info/xdrv_57_tasmesh.md`. What differs on ESP32:

- The ESP-NOW receive callback runs in the Wi-Fi task, so a node hands each packet to the main loop through a small FreeRTOS queue (8 entries, about 1.6 kB, created the first time `MeshNode` runs).
- The channel is set with `esp_wifi_set_channel`, the same sequence as WizMote, and Wi-Fi and the web server are turned off the way they already are on ESP8266 ("disabled by design" in the documentation; a broker keeps its Wi-Fi). Keeping Wi-Fi on an ESP32 node would be possible but is untested here, and with several access points a node could change channel and lose the broker, so I did not add it; tell me if you want it as an option. The peer interface is STA on a node and stays AP on a broker.
- `MeshNode` is refused on a running broker.

The ESP8266 behaviour should not change: its node functions are moved, not rewritten.

Before any PR I plan to test one ESP32 broker with one ESP32 node, plus an ESP8266 node as a regression check, and to report the flash and RAM cost. P4, C6 and H2 would not be covered. Would a PR along these lines be welcome?
