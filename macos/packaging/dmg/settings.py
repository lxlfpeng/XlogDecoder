# Evaluated by dmgbuild with the app and background paths supplied via -D.
format = "UDZO"
files = [defines["app"]]
symlinks = {"Applications": "/Applications"}
icon = defines["app"] + "/Contents/Resources/AppIcon.icns"
background = defines["background"]
window_rect = ((120, 120), (680, 390))
icon_locations = {"XlogDecoder.app": (166, 224), "Applications": (514, 224)}
icon_size = 108
text_size = 14
