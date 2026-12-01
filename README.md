# ani-cli NetBSD patch

Patches [ani-cli](https://github.com/pystardust/ani-cli) 5.2.0 to pick the same stream on NetBSD as on other systems.

## Quick start

As root:

```sh
curl -fsSLO https://raw.githubusercontent.com/Mahir007/ani-cli_netbsd/netbsd-patch/netbsd-fix.sh
sh netbsd-fix.sh
```

If root can't find `ani-cli`, pass its path:

```sh
sh netbsd-fix.sh /usr/local/bin/ani-cli
```

Run it again after `ani-cli -U`, which restores the upstream code.

## What it changes

ani-cli sorts its stream links by quality with `sort -n -r -s` and plays the first link of the quality you ask for. On NetBSD, `-r` also reverses the order of links with the same quality, so ani-cli picks the last server listed for a quality instead of the first. The script replaces it with `sort -s -k1,1nr`, which keeps that order.

## Troubleshooting

### Unrecognised ani-cli version

The script only patches ani-cli 5.2.0. Update an older version with `ani-cli -U` first. If you already have 5.2.0 or later, upstream changed the line the script patches. The script leaves the file as it was.

### Downloads have no sound or don't start

ani-cli looks for `ffmpeg`, and pkgsrc puts the version in the binary's name (`ffmpeg7`). Without it, `ani-cli -d` stops with `Neither yt-dlp nor ffmpeg found`, or uses yt-dlp, which saves shows with a separate audio track without sound. As root, link both tools, using the version you have in `/usr/pkg/bin`:

```sh
ln -s /usr/pkg/bin/ffmpeg7 /usr/local/bin/ffmpeg
ln -s /usr/pkg/bin/ffprobe7 /usr/local/bin/ffprobe
```

Update the links if pkgsrc moves to a newer ffmpeg.
