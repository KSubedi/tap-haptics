# tap-haptics

Haptic-style feedback for tap-to-click on Linux laptops, using the built-in speakers.

Tap-to-click is quiet and convenient, but a tap gives nothing back: no click, no bump. MacBooks solve this with a vibration motor under the trackpad. Most other laptops have no such motor, but they do have speakers bolted into the same chassis as the palm rest. tap-haptics plays a very short, very low pulse through them on every tap, which you feel in your hand more than you hear.

It is not real haptics. On a good day it is a soft thud under your palm that makes a tap feel like it landed.

## What it does

- **In a quiet room:** each tap plays a short low double pulse (80 Hz: a 6 ms bump, a 6 ms pause, then 12 ms) that is felt through the palm rest.
- **While audio is playing:** a pulse cannot be felt over music, so it mixes in an audible thump instead, set a fixed amount above whatever is playing. Music on another output (headphones, a USB DAC, Bluetooth) does not count; the speakers keep giving the pulse.
- **Near full volume:** nothing can be louder than the music, so it dips the volume for a few tens of milliseconds around the thump.
- **Only for taps:** presses of the mechanical button stay silent (they already click), and so do palm taps while you type.
- **Only while you use the trackpad:** the audio hardware is opened when your finger touches the pad and released five seconds after, so it is not held awake.

It talks to libinput directly, so it works under any compositor or X11 desktop.

## Requirements

- Linux with systemd, PipeWire (with `pipewire-pulse`) or PulseAudio, and `pactl`
- Python 3 with NumPy
- libinput, alsa-lib and libpulse (already present on any desktop install)
- A laptop with a touchpad and built-in speakers, with tap-to-click turned on in your desktop

| Distribution | Packages |
|---|---|
| Arch | `python-numpy libpulse` |
| Debian / Ubuntu | `python3-numpy pulseaudio-utils` |
| Fedora | `python3-numpy pulseaudio-utils` |

## Install

```sh
git clone https://github.com/KSubedi/tap-haptics
cd tap-haptics
./install.sh
```

The installer copies the program to `/usr/local/bin`, sets up a systemd service that runs as you, and writes a starter config to `~/.config/tap-haptics.conf`. It asks for root once.

Then tap the touchpad. To see what was detected on your machine:

```sh
tap-haptics --check
```

`./uninstall.sh` removes it again and leaves your config in place.

## Tuning

How well this works depends on your laptop's speakers and chassis, so expect to spend a few minutes tuning. Edit `~/.config/tap-haptics.conf`; saved changes apply on the next touch, with no restart. [`tap-haptics.conf.example`](tap-haptics.conf.example) documents every setting.

The three that matter most:

| Setting | Default | What it changes |
|---|---|---|
| `haptic_hz` | `80` | Pulse frequency. Below about 70 Hz most laptop speakers produce nothing; above about 100 Hz the pulse becomes audible quickly. |
| `haptic_pattern` | `6-6-12` | The pulse, as pulse-gap-pulse lengths in ms. A single number is a single pulse. Longer pulses are purer and quieter but feel later; shorter ones are snappier but turn into a tick. |
| `level_db` | `-4` | Pulse strength, in dB below full speaker output. |

Useful starting points if the default does nothing for you: try `haptic_pattern = 50` (a clear single thump that is easy to judge), then shorten it until it feels like a tap.

If you prefer an audible click to a pulse, set `sound = click` and `level_db` to around `-26`.

Make sure the tap settings at the bottom of the config (`tap_drag`, `drag_lock`, `tap_button_map`, `dwt`) match your desktop's touchpad settings. tap-haptics detects taps on its own, and if the two disagree you will get feedback for taps your desktop ignored, or none for taps it accepted.

## Working while muted

On many laptops muting flips a hardware switch on the sound card, and that silences the pulse too. If your machine has the direct speaker input (`tap-haptics --check` shows a "direct output"), you can keep the pulse while muted by telling WirePlumber to mute in software instead. [`extras/51-speaker-soft-mute.conf`](extras/51-speaker-soft-mute.conf) has the setting and the steps.

Without a direct output the pulse shares the muted stream, and there is no way around it.

## How it works

**Detecting taps.** A tap is not a hardware event; libinput synthesises it from finger movement, inside your compositor, and does not tell anyone else. tap-haptics opens its own libinput context on the touchpad, configured the same way, and so reaches the same verdict a moment after your finger lifts. It also adds your keyboards to that context, for one reason: libinput's disable-while-typing needs to see key activity to suppress palm taps. Key events are discarded without being read. To tell a tap from a press of the mechanical button, which libinput reports identically, it asks the kernel whether the physical button is down.

**Making the pulse.** The pulse is a few cycles of a sine wave under a smooth envelope. Laptop speakers cannot reproduce true sub-bass, so this is not inaudible; it sits at the lowest frequency the speakers can still move, where your hand is more sensitive than your ear.

**Getting it to the speakers.** There are two paths:

- *Direct.* Laptops using Intel's Sound Open Firmware often expose a second speaker input on the DSP ("Deepbuffer Speaker"). The system volume is applied in software before the DSP, so sound sent to this input ignores the volume setting and still works at 0 %. tap-haptics uses it automatically when it exists.
- *Through PipeWire/PulseAudio.* Everywhere else, and always for the over-audio thump. The stream is sent as floating-point samples scaled above 1.0 to undo the volume setting, so the sound comes out at the level you chose wherever the volume slider is.

**Knowing when audio is playing.** While the pad is in use it listens to the speaker sink's monitor and measures the playback level. That decides between pulse and thump, and sets how loud the thump is.

## Limits

- It has been developed and tuned on a single laptop (ASUS Zenbook S14 UX5406, Sound Open Firmware, PipeWire). Detection is written to be generic, but other machines are untested. Reports are welcome.
- Without the direct speaker input, the pulse follows mute, and gets weaker at very low volume settings because there is a limit to how far a stream can be boosted.
- Muting silences the pulse unless you set up software mute (see "Working while muted").
- The direct speaker input is only held open while the sound server is running and you are touching the pad. This matters: a session manager that starts while something else holds that input can fail to set up the sound card at all. tap-haptics lets go as soon as it sees the server's outputs disappear.
- Feedback always comes from the built-in speakers, never from headphones or an external output. While music plays on another output you get the same pulse as in a quiet room, which may be hard to notice under it. Setting `follow_output = true` switches the speakers to the audible thump in that case, with `away_offset_db` tuned by ear, since tap-haptics cannot know how loud the other output really is. On laptops that switch one output between speakers and headphones, there is no feedback while headphones are plugged in.
- With very loud music at full volume, the thump can be hard to hear even with the volume dip.
- The volume dip changes the real system volume for a moment, so a volume indicator may flicker.

## Privacy and permissions

Reading touchpad events requires the `input` group, which also allows reading keyboards. Rather than adding your whole login session to that group, the installer creates a systemd service that runs as you with the group added for that one process.

tap-haptics opens keyboards only so that libinput can detect typing. It never reads, stores or sends key events, and has no network code. The whole program is one file; read it before you trust it.

## License

MIT. See [LICENSE](LICENSE).
