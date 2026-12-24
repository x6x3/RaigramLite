# Raigram Lite

A tweak for jailbroken iPhones that adds ghost mode, deleted messages, call recording and unlimited accounts to Telegram.

## What it does

| Switch | What happens | At first |
|---|---|---|
| Ghost Mode | Hides online, typing, read receipts, listened and viewed marks, and story views. Each has its own switch. | Off |
| Keep Deleted Messages | Messages stay in the chat after they are deleted, and are listed in one place. | On |
| Keep Disappearing Messages | Messages with a timer stay. | On |
| Record Calls | Saves both sides of a call as an `.m4a` file. | Off |
| Hide Raigram Lite | Keeps the tweak's own button and menu out of screenshots. | On |
| Hide Telegram | Keeps all of Telegram out of screenshots. | Off |
| Unlimited Accounts | Adds an account past Telegram's limit. | On |

Open it with the button in Telegram's settings, or hold two fingers anywhere in Telegram.

Messages and recordings stay on the iPhone. The tweak makes no connections of its own.

In some countries you need the other person's permission to record a call.

## Install

Add `https://x6x3.github.io/repo/` to Sileo or Zebra, then install **Raigram Lite**. It needs iOS 14 or later. It replaces TeleUnlimt, which does only the accounts part.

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
