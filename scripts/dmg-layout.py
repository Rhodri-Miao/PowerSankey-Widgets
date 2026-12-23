"""Write a Finder icon layout without opening Finder or recording user paths."""
from pathlib import Path
import sys
from ds_store import DSStore
from mac_alias import Alias, Bookmark
from mac_alias.bookmark import URL, kBookmarkVolumePath, kBookmarkVolumeURL

root = Path(sys.argv[1])
volume = sys.argv[2]
app = "PowerSankey Widgets.app"
art = str(root / ".background" / "install.tiff")
target = "/Volumes/" + volume
background = Alias.for_file(art)
background.volume.posix_path = target.encode()
bookmark = Bookmark.for_file(art)
bookmark.tocs[0][1][kBookmarkVolumePath] = target
bookmark.tocs[0][1][kBookmarkVolumeURL] = URL("file://" + target)
window = dict(ShowStatusBar=False, ShowPathbar=False, ShowToolbar=False,
              ShowSidebar=False, ContainerShowSidebar=False, SidebarWidth=0,
              WindowBounds="{{220, 160}, {600, 352}}")
icons = dict(viewOptionsVersion=1, backgroundType=2,
             backgroundColorRed=1., backgroundColorGreen=1., backgroundColorBlue=1.,
             backgroundImageAlias=background.to_bytes(), arrangeBy="none",
             showIconPreview=True, showItemInfo=False, labelOnBottom=True,
             gridOffsetX=0.0, gridOffsetY=0.0, gridSpacing=100.0,
             textSize=13.0, iconSize=108.0, scrollPositionX=0.0, scrollPositionY=0.0)
with DSStore.open(str(root / ".DS_Store"), "w+") as db:
    db["."]["bwsp"] = window
    db["."]["icvp"] = icons
    db["."]["pBBk"] = bookmark
    db["."]["vSrn"] = ("long", 1)
    db["."]["icvl"] = ("type", b"icnv")
    db[app]["Iloc"] = (146, 156)
    db["Applications"]["Iloc"] = (454, 156)
