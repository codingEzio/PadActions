# PadActions

[简体中文使用说明](README.zh-CN.md)

Turn a game controller into shortcuts, mouse buttons and app launchers on macOS.
The native app has a Simplified Chinese interface and an interactive button guide.

## Build and run

Use an Apple silicon Mac running macOS 27 with Xcode installed.
See [requirements](requirements.json) for the toolchain. No packages or online services are required.

```sh
./mapper build
./mapper run
```

Keep PadActions.app in a writable directory. It stores mappings and controller
aliases in the adjacent Local folder. Run one copy at a time.

## Try one button

1. Connect a controller supported by Apple's GameController framework.
   While paused, press a button to select it. For R3, press the right stick straight down.
   The diagram shows a sample layout. Compatibility modes can report different names.
2. Choose an app under 启动应用 and save with 保存映射. If Spotify is installed,
   绑定 Spotify fills in the app for you. A fresh checkout has no bindings.
3. Enable the switch at the top right and press the button again.
   Pause to change or clear a binding. Each launch starts paused.

Opening an app needs no Accessibility access. To send keys or mouse clicks,
manually allow PadActions in System Settings → Privacy & Security → Accessibility.
Rebuilding may require renewing permission. Shortcuts go to the system or the
frontmost app. Original controller input still reaches other apps.

A held button fires once. Pause, disconnect and normal exit release held inputs.
Forced termination or revoking permission can prevent delivery of a release.

## Inspect and test

After building, run `./mapper devices` or `./mapper mappings` for read-only JSON.
Mapping output can include local file paths. Keep it private.
Run `./mapper test` for isolated event, storage and offscreen UI checks.
These checks do not exercise physical buttons or send system input.

Licensed under [GPL-3.0-only](LICENSE).
