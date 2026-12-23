#!/bin/zsh
# Renders the ships, the attackers and the title's planet again, and puts them
# where the game loads them. About ten minutes on Apple silicon.
#   tools/ship_art/render.sh [WORKDIR]
# WHICH="title Viper" renders only those (see pictures.py).
# Blender/Starships.blend is the finished models: edit it by hand and run this.
# kit.py, studio.py, fleet.py, raiders.py and globe.py (run in that order, in one
# namespace) built it; running those again replaces every model in it.
set -euo pipefail
cd "$(dirname "$0")/../.."
W="${1:-$HOME/Developer/Builds/StarshipCommand/art/renders}"
RES="${RES:-Sources/StarshipCommandApp/Resources}"
B="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
mkdir -p "$W"
"$B" --background Blender/Starships.blend --python-exit-code 1 --python-expr "
g = {'OUT': '$W', 'WHICH': '${WHICH:-}'.split()}
for f in ('studio', 'pictures'): exec(compile(open('tools/ship_art/' + f + '.py').read(), f, 'exec'), g)" | { grep -v "Saved: \|^Fra:\|^$" || true; }
python3 tools/ship_art/pack.py "$W" "$RES"
