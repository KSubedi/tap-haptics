# tap-haptics

Haptic-style feedback for tap-to-click on Linux laptops, using the built-in speakers.

Tap-to-click is quiet and convenient, but a tap gives nothing back: no click, no bump. MacBooks solve this with a vibration motor under the trackpad. Most other laptops have no such motor, but they do have speakers bolted into the same chassis as the palm rest. tap-haptics plays a very short, very low pulse through them on every tap, which you feel in your hand more than you hear.

It is not real haptics. On a good day it is a soft thud under your palm that makes a tap feel like it landed.

## What it does

- **In a quiet room:** each tap plays a short low pulse (80 Hz for 12 ms, shaped and phased to be felt more than heard) through the palm rest.
- **While audio is playing:** the quiet pulse cannot be felt over music, so it mixes in a louder, higher-pitched one (200 Hz) instead, set a fixed amount above whatever is playing. Music on another output (headphones, a USB DAC, Bluetooth) does not count; the speakers keep giving the pulse.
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
| `haptic_pattern` | `12` | Pulse length in ms. Longer is purer and quieter but feels later; shorter is snappier but turns into a tick. Several numbers make a pulse-gap-pulse pattern, such as `6-6-12`. |
| `haptic_shape` | `push` | The shape of each pulse: `sine`, `knock`, `swell`, `push` or `pull`. |
| `haptic_phase` | `opposite` | Whether the left and right speakers move against each other (`opposite`) or together (`same`). |
| `level_db` | `0` | Pulse strength, in dB below full speaker output. |

Useful starting points if the default does nothing for you: try `haptic_pattern = 50` with `haptic_shape = sine` (a clear single thump that is easy to judge), then shorten it until it feels like a tap.

If you prefer an audible click to a pulse, set `sound = click` and `level_db` to around `-26`.

Make sure the tap settings at the bottom of the config (`tap_drag`, `drag_lock`, `tap_button_map`, `dwt`) match your desktop's touchpad settings. tap-haptics detects taps on its own, and if the two disagree you will get feedback for taps your desktop ignored, or none for taps it accepted.

## Why these defaults

The defaults were tuned by hand and by ear on one laptop. The goal was the most movement under the palm for the least sound in the air. Each choice has a reason, and each is worth revisiting on different hardware.

- **80 Hz.** Hearing gets less sensitive as pitch drops, faster than touch does, so low pitches favour feel over sound. Much below that, the speakers produce very little. A sweep from 60 to 200 Hz found no pitch where the chassis resonated: feel and loudness both rose steadily with frequency. With no free lunch on offer, the lowest usable pitch gives the least audible pulse.
- **The `push` shape.** A plain 80 Hz pulse is weak, because small speakers barely move that low. `push` adds a second component at twice the pitch (160 Hz), where the same speakers respond much better, so more of the pulse actually reaches the chassis. It also makes each cycle lopsided, moving fast one way and slowly back. Research on "pulling" illusions finds that this kind of asymmetric vibration is felt as a force in one direction, which reads more like a knock than a hum.
- **12 ms.** Haptic design guides put a crisp click at 10 to 20 ms. At 80 Hz, 12 ms is about one cycle: long enough for the lopsided shape to register, short enough to feel like a tap and not a buzz. This one was settled by feel, stepping between 6 and 30 ms.
- **Opposite phase.** At 80 Hz a sound wave is over four metres long, far more than the distance between the two speakers. When the speakers push in opposite directions, their sound largely cancels in the air, while each still pushes against the chassis. Measured with the laptop's own microphone, a 100 Hz tone came out about 8 dB quieter this way.
- **Full strength.** Opposite phase is what makes this bearable: the sound it removes leaves room to drive the speakers as hard as they go.

- **Over audio: the same pulse at 200 Hz.** The sweep showed that both feel and loudness climb with pitch. In silence that argues for going low; over music it argues for going high, because the pulse now has to compete. 200 Hz was the top of the range tested. It is a plain `sine` with both speakers in phase (`loud_shape`, `loud_phase`): the `push` shape with opposite phase, used at first, crackled over audio on the test machine even though the signal sent to the speakers was clean, so the laptop's own speaker processing is the likely cause. A kick-drum style thump is also available as `loud_sound = thump`. The pulse runs longer here, 20 ms, which carries more energy at the same peak level.
- **Over audio: sized to what is playing.** The pulse is set 15 dB above the loudest 300 ms of the last two seconds, so a tap that lands in a pause between words is not sized for the pause. It is also kept small enough to fit on top of the playback's recent peaks: the two are added, and a sum past full scale clips, which is heard as a crackle. If an app's own volume is set above 100 %, playback sits at full scale and there is little room left for the pulse.

If you feel nothing, try `haptic_phase = same` first, then a higher `haptic_hz`. If it is too loud, lower `level_db` or switch `haptic_shape` to `sine`.

## When the same pulse sounds different

On the test machine the quiet pulse did not always sound the same, with nothing changed in the settings. The cause turned out to be whether the speakers were already awake.

When no app has an audio stream open, the system closes the speakers and powers down the amplifier. A tap then has to wake them, and the pulse is over almost before they are fully up. When something already has a stream open (music that stopped a few seconds ago, or a browser tab holding a silent stream), the speakers are running and the sound chip's own processing is fully engaged. Recorded with the laptop's microphone, the same pulse came out with about 11 dB less in the 60 to 110 Hz range and about 8 dB more in the 200 to 500 Hz range when the speakers were awake: less thump, more sound.

If you notice this, the `awake_` settings give the pulse a different pitch, shape, pattern and level for the awake state only. What worked on the test machine was a 150 Hz `sine` pulse, 20 ms long, at `awake_trim_db = -20`. They are blank by default because the size of the effect depends on the hardware.

To see what the daemon decides on each tap, including whether it considered the speakers awake, set `debug = true` and read `journalctl -u tap-haptics`.

## A firmware hang this works around

On the test machine (Intel Panther Lake, Sound Open Firmware) the speakers could go completely silent, music included, until the audio stream was restarted. The cause is a firmware or driver bug that the daemon's way of working exposes: if the direct speaker input is held ready while the system's own speaker stream closes and later starts again, that stream hangs a few hundred frames in. In practice that meant resting a finger on the touchpad through a few seconds of silence, and then any sound starting.

The daemon avoids it by watching the speaker stream while its own input is open and readying that input afresh as soon as the speakers go to sleep. Should the stream hang anyway, the daemon restarts it and logs `speaker stream stalled` in `journalctl -u tap-haptics`.

## Working while muted

On many laptops muting flips a hardware switch on the sound card, and that silences the pulse too. If your machine has the direct speaker input (`tap-haptics --check` shows a "direct output"), you can keep the pulse while muted by telling WirePlumber to mute in software instead. [`extras/51-speaker-soft-mute.conf`](extras/51-speaker-soft-mute.conf) has the setting and the steps.

Without a direct output the pulse shares the muted stream, and there is no way around it.

## How it works

**Detecting taps.** A tap is not a hardware event; libinput synthesises it from finger movement, inside your compositor, and does not tell anyone else. tap-haptics opens its own libinput context on the touchpad, configured the same way, and so reaches the same verdict a moment after your finger lifts. It also adds your keyboards to that context, for one reason: libinput's disable-while-typing needs to see key activity to suppress palm taps. Key events are discarded without being read. To tell a tap from a press of the mechanical button, which libinput reports identically, it asks the kernel whether the physical button is down.

**Making the pulse.** The pulse is a few cycles of a sine wave under a smooth envelope. Laptop speakers cannot reproduce true sub-bass, so this is not inaudible; it sits at the lowest frequency the speakers can still move, where your hand is more sensitive than your ear.

**Getting it to the speakers.** There are two paths:

- *Direct.* Laptops using Intel's Sound Open Firmware often expose a second speaker input on the DSP ("Deepbuffer Speaker"). The system volume is applied in software before the DSP, so sound sent to this input ignores the volume setting and still works at 0 %. tap-haptics uses it automatically when it exists.
- *Through PipeWire/PulseAudio.* Everywhere else, and always for the over-audio pulse. The stream is sent as floating-point samples scaled above 1.0 to undo the volume setting, so the sound comes out at the level you chose wherever the volume slider is.

**Knowing when audio is playing.** While the pad is in use it listens to the speaker sink's monitor and measures the playback level. That decides between the quiet pulse and the over-audio one, and sets how loud the latter is.

## Limits

- It has been developed and tuned on a single laptop (ASUS Zenbook S14 UX5406, Sound Open Firmware, PipeWire). Detection is written to be generic, but other machines are untested. Reports are welcome.
- Without the direct speaker input, the pulse follows mute, and gets weaker at very low volume settings because there is a limit to how far a stream can be boosted.
- Muting silences the pulse unless you set up software mute (see "Working while muted").
- The direct speaker input is only held open while the sound server is running and you are touching the pad. This matters: a session manager that starts while something else holds that input can fail to set up the sound card at all. tap-haptics lets go as soon as it sees the server's outputs disappear.
- Feedback always comes from the built-in speakers, never from headphones or an external output. While music plays on another output you get the same pulse as in a quiet room, which may be hard to notice under it. Setting `follow_output = true` switches the speakers to the louder over-audio pulse in that case, with `away_offset_db` tuned by ear, since tap-haptics cannot know how loud the other output really is. On laptops that switch one output between speakers and headphones, there is no feedback while headphones are plugged in.
- With very loud music at full volume, the pulse can be hard to notice: nothing can be louder than the music then.

## Privacy and permissions

Reading touchpad events requires the `input` group, which also allows reading keyboards. Rather than adding your whole login session to that group, the installer creates a systemd service that runs as you with the group added for that one process.

tap-haptics opens keyboards only so that libinput can detect typing. It never reads, stores or sends key events, and has no network code. The whole program is one file; read it before you trust it.

## License

MIT. See [LICENSE](LICENSE).
