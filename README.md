# Spice

A native macOS writing app with a 1.65-second star warp entrance, a static night sky with randomized shooting stars and occasional bursts roughly every two minutes, and a central plain-text editor set in 18 pt Literata Regular with 26 pt leading (with serif fallbacks). Opens in macOS fullscreen.

Open `Spice.app`, then click the central writing area. Typing hides the controls. Escape reveals them. Command-S saves UTF-8 plain text; Command-Shift-S saves a separate copy. The latest draft is recovered automatically on the next launch. Standard editing shortcuts work.

The fullscreen button in the top right lets you return to a window. Command-Q quits. Reduce Motion skips the warp and sky animations.

## Build on macOS

With Apple's Command Line Tools installed, open Terminal in the downloaded project folder and run `zsh build.sh`. Open the resulting `Spice.app` in Finder. Spice includes the 18 pt optical size of Literata Regular under the [SIL Open Font License 1.1](Sources/Fonts/OFL-Literata.md). It loads the font privately at launch, so no system installation is needed.

The sky schedules up to 30 frames per second during the launch warp and brief meteor windows. Between events it schedules no animation frames. Reduce Motion keeps the sky still throughout.
