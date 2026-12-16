"""Set Finder icon positions and instructions on the mounted staging volume."""
from pathlib import Path
from sys import argv
from ds_store import DSStore
from mac_alias import Alias

root = Path(argv[1])
background = Alias.for_file(str(root / ".background/Install.png"))
background.volume.posix_path = b"/Volumes/GridWave"
with DSStore.open(str(root / ".DS_Store"), "w+") as db:
    db["."]["bwsp"] = {
        "ShowToolbar": False, "ShowStatusBar": False, "ShowPathbar": False,
        "ShowSidebar": False, "ShowTabView": False, "ContainerShowSidebar": False,
        "WindowBounds": "{{150, 150}, {620, 360}}", "SidebarWidth": 0,
    }
    db["."]["icvp"] = {
        "viewOptionsVersion": 1, "backgroundType": 2, "backgroundImageAlias": background.to_bytes(),
        "gridOffsetX": 0.0, "gridOffsetY": 0.0, "gridSpacing": 100.0, "arrangeBy": "none",
        "iconSize": 106.0, "textSize": 14.0, "labelOnBottom": True,
        "showIconPreview": True, "showItemInfo": False, "scrollPositionX": 0.0, "scrollPositionY": 0.0,
    }
    db["."]["vSrn"] = ("long", 1)
    db["."]["vstl"] = ("type", b"icnv")
    db["GridWave.app"]["Iloc"] = (153, 181)
    db["Applications"]["Iloc"] = (467, 181)
