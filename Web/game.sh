# What BBCGameKit/Web/web.sh needs to know about this game.
NAME='Starship Command'                   # the game's title; without the space, the start of its module names
KIND=painted                              # it paints its picture with Core Graphics
APP_FILES=(Art Audio HiResView Input Painter Screen)
PICTURES=(Sources/StarshipCommandApp/Resources=StarshipCommand_StarshipCommandApp.bundle)
FONTS=('Menlo-Bold:·←→↑↓' 'Menlo-Regular:·')
PORT=8144                                 # where ./web.sh serve puts it on this Mac
# The parts of main.swift that are not tied to a Mac window: the function keys, the mouse and the frame loop. And the scenes that the
# Mac's --snapshot saves, for the tests.
take() {
  { echo 'import AppleShims'; echo 'import BBCController'; echo 'import StarshipCommandCore'; echo 'final class AppDelegate: Player {'
    web "$FROM/main.swift" | sed -n '/^    private func flyWith/,/^}/p' | sed -e 's/^    private /    /' -e 's/window\.toggleFullScreen(nil)/js_fullscreen()/' \
      -e 's/view\.bounds\.size/size/' -e 's/; view\.needsDisplay = true//' -e 's/^\( *\)view\.needsDisplay = true$//' -e 's/^\( *\)if stepped { view\.needsDisplay = true }$//' \
      -e 's/func tick(_ link: CADisplayLink)/func tick(_ now: Double)/' -e '/let now = link\.timestamp/d'; } > "$APP/Frame.swift"
  { echo 'import AppleShims'; echo 'import StarshipCommandCore'; echo 'enum Snapshot {'
    web "$FROM/Snapshot.swift" | sed -n '/^    private static func makeSession/,/^}/p' | sed -e 's/static func run(outputDirectory: String)/static func run(_ shoot: (Session, String) -> Void)/' \
      -e '/^        let dir = /,/^        }$/d' -e 's/shoot(s, /shoot(s, /'; } > "$APP/Snapshot.swift"
}
# Export.swift draws the title on this Mac, with this.
take_art() {
  { echo 'import BBCFrame'; echo 'import CoreGraphics'; sed -n '/private static let logo: CGImage/,/^    }()/p' "$FROM/Screen.swift" | sed 's/private static //'; } > "$1/Logo.swift"
}
