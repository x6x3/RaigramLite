# Raigram Lite

A tweak for jailbroken iPhones that adds ghost mode, deleted messages, call recording and unlimited accounts to Telegram.

## Features

- **Ghost Mode**:
  - Hide online, typing and read receipts.
  - Hide story views, and listened or viewed marks.
- **Messages**:
  - Keep deleted messages, with a searchable list.
  - Keep disappearing messages.
- **Calls**:
  - Record calls, then play or share them.
- **Screenshots**:
  - Hide the tweak, or all of Telegram.
- **Accounts**:
  - Add unlimited accounts.

Open it from Telegram's settings, or hold two fingers anywhere in Telegram. Everything stays on your iPhone.

## Install

Add `https://x6x3.github.io/repo/` to Sileo or Zebra, then install **Raigram Lite**. It needs iOS 14 or later.

| Package | Jailbreak |
|---|---|
| `iphoneos-arm` | Rootful |
| `iphoneos-arm64` | Rootless |
| `iphoneos-arm64e` | RootHide |

## Build

You need Xcode, `ldid` and `dpkg`.

```sh
make
```

The packages are written to `out/`.

Not made by or connected to Telegram.
