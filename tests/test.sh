#!/bin/sh
set -eu

fail() {
    printf "FAIL: %s\n" "$1" >&2
    exit 1
}

[ "$#" -eq 1 ] || fail "usage: $0 path/to/upstream/ani-cli"

script="$PWD/netbsd-fix.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
target="$work/ani-cli"

cp "$1" "$target"
chmod 750 "$target"
out="$(sh "$script" "$target")" || fail "script failed on upstream"
case "$out" in
    "Patched "*) ;;
    *) fail "script printed: $out" ;;
esac
grep -qF 'sort -n -r -s' "$target" && fail "a quality sort is left unpatched"
[ "$(ls -l "$target" | cut -c1-10)" = "-rwxr-x---" ] || fail "mode not kept"
[ "$(ls -A "$work")" = "ani-cli" ] || fail "left extra files behind"

cp "$target" "$work/before"
out="$(sh "$script" "$target")" || fail "second run failed"
case "$out" in
    "Nothing to fix in "*) ;;
    *) fail "second run printed: $out" ;;
esac
cmp -s "$target" "$work/before" || fail "second run changed the file"
rm "$work/before"

# Upstream's own parsers, run on canned pages instead of the live site, so a
# NetBSD incompatibility in a later upstream fails here. Two 720p links come
# from different servers and must stay in the page's order.
cat >"$work/search.html" <<'EOF'
<script>s={items:[{id:"AbC_1",external_ids:{mal:["52991"],anilist:["154587"]},title:{romaji:"Sousou no Frieren",english:"Frieren: Beyond Journey’s End",native:"葬送のフリーレン"},format:"TV",status:"FINISHED"},{id:"dEf-2",external_ids:{anilist:["21"]},title:{romaji:"One Piece",native:"ワンピース"},format:"TV"}],entityItems:[]}</script>
EOF
cat >"$work/watch.html" <<'EOF'
<script>e=[{number:1,title:"a"},{number:2,title:"b"},{number:2},{number:12.5}];x.number=3;
a=[];a[0]={language:"en",label:"English",file:"https://s.test/hoisted.vtt",default:true};return {tracks:[{track:"sub",providers:[{provider:"p1",servers:[{server:"Vid",headers:{Origin:"https://ref.test",Referer:"https://ref.test/"},embed:null,streams:[{url:"https://cdn.test/hls/master.m3u8",format:"hls",quality:null}]},{server:"Mp4",headers:{Referer:"https://mp4.test/"},embed:null,streams:[{url:"https://mp4.test/v.mp4",format:"mp4",quality:"480p"}]}],subtitles:[{language:"ja",label:"Japanese",file:"https://s.test/ja.vtt",default:true},{language:"en",label:"English",file:"https://s.test/en.vtt",default:false}]},{provider:"p2",servers:[{server:"Alt",headers:{Referer:"https://alt.test/"},embed:null,streams:[{url:"https://alt.test/bad.m3u8",format:"hls"},{url:"https://alt.test/a.mp4",format:"mp4",quality:"720p"}]}],subtitles:a}]},{track:"dub",providers:[{provider:"p3",servers:[{server:"Dub",headers:{Referer:"https://dub.test/"},embed:null,streams:[{url:"https://dub.test/d.mp4",format:"mp4",quality:"1080p"}]}],subtitles:[]}]}],config:{}}</script>
EOF
printf '%s\r\n' '#EXTM3U' \
    '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="ja",DEFAULT=NO,URI="audio/ja.m3u8"' \
    '#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="en",DEFAULT=YES,URI="/audio/en.m3u8"' \
    '#EXT-X-STREAM-INF:BANDWIDTH=800000,RESOLUTION=640x360,AUDIO="aud"' \
    '360/index.m3u8' \
    '#EXT-X-STREAM-INF:BANDWIDTH=5000000,RESOLUTION=1920x1080,AUDIO="aud"' \
    'https://other.test/1080.m3u8' \
    '#EXT-X-STREAM-INF:BANDWIDTH=2800000,RESOLUTION=1280x720,AUDIO="aud"' \
    '//cdn2.test/720.m3u8' >"$work/master.m3u8"

functions="$(sed -n '/^miruro_search() {/,/^}/p; /^miruro_episodes() {/,/^}/p; /^miruro_m3u8() {/,/^}/p
    /^miruro_media() {/,/^}/p; /^select_quality() {/,/^}/p' "$target")"
for name in miruro_search miruro_episodes miruro_m3u8 miruro_media select_quality; do
    printf "%s\n" "$functions" | grep -q "^$name() {" || fail "can't find $name"
done

actual="$({
    printf "%s\n" "$functions"
    cat <<EOF
miruro_base=https://miruro.test
miruro_curl() {
    for _arg; do
        case "\$_arg" in
            */search) cat "$work/search.html" ;;
            */watch/*) cat "$work/watch.html" ;;
            */master.m3u8) cat "$work/master.m3u8" ;;
            */bad.m3u8) echo "<html>" ;;
        esac
    done
}
EOF
    cat <<'EOF'
echo "# search"
miruro_search frieren
echo "# episodes"
miruro_episodes "154587:AbC_1:52991" | paste -s -d ' ' -
anime_id="154587:AbC_1:52991"
echo "# sub"
miruro_media 1 sub && printf "%s\n" "$links"
echo "# quality"
select_quality 720
printf "%s\n" "$video_link" "$refr" "$origin" "$hls" "$audio_link" "$sub_link"
echo "# dub"
miruro_media 1 dub && printf "%s\n" "$links"
EOF
} | sh 2>&1)" || fail "parsers exited with an error: $actual"

tab="$(printf '\t')"
expected="# search
154587:AbC_1:52991${tab}Frieren: Beyond Journey’s End
21:dEf-2:${tab}One Piece
# episodes
1 2 3 12.5
# sub
1080p Vid >https://other.test/1080.m3u8|https://ref.test/|https://ref.test|1|https://cdn.test/audio/en.m3u8|https://s.test/en.vtt
720p Vid >https://cdn2.test/720.m3u8|https://ref.test/|https://ref.test|1|https://cdn.test/audio/en.m3u8|https://s.test/en.vtt
720p Alt >https://alt.test/a.mp4|https://alt.test/|https://alt.test|0||https://s.test/hoisted.vtt
480p Mp4 >https://mp4.test/v.mp4|https://mp4.test/|https://mp4.test|0||https://s.test/en.vtt
360p Vid >https://cdn.test/hls/360/index.m3u8|https://ref.test/|https://ref.test|1|https://cdn.test/audio/en.m3u8|https://s.test/en.vtt
# quality
https://cdn2.test/720.m3u8
https://ref.test/
https://ref.test
1
https://cdn.test/audio/en.m3u8
https://s.test/en.vtt
# dub
1080p Dub >https://dub.test/d.mp4|https://dub.test/|https://dub.test|0||"
[ "$actual" = "$expected" ] || {
    printf "%s\n" "$expected" >"$work/expected"
    printf "%s\n" "$actual" >"$work/actual"
    diff -u "$work/expected" "$work/actual" >&2 || true
    fail "parsers printed something else"
}

refused() {
    cp "$work/case" "$work/case.orig"
    if sh "$script" "$work/case" >/dev/null 2>&1; then
        fail "$1: accepted"
    fi
    cmp -s "$work/case" "$work/case.orig" || fail "$1: file changed"
    [ ! -e "$work/case.tmp" ] || fail "$1: left temp file"
    rm "$work/case" "$work/case.orig"
}

printf 'echo hello\n' >"$work/case"
refused "unrelated file"

printf '%s\n' 'version_number="5.1.8"' 'x | sort -g -r -s)' >"$work/case"
refused "older version"

printf '%s\n' 'version_number="5.2.0"' 'x | sort -n -r -s)' 'if true' >"$work/case"
refused "syntax error"

if sh "$script" "$work/missing" >/dev/null 2>&1; then
    fail "missing file: accepted"
fi

printf "ok\n"
