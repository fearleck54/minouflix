"""Bannière Android TV 640x360 : image dessinée une fois pour toutes (assets/tv_banner.png, refonte graphique du 08/12/2026) ; ce script la copie à l'endroit demandé."""
import shutil
import sys

shutil.copyfile("assets/tv_banner.png", sys.argv[1])
