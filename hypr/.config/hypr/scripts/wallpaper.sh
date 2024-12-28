swaybg -i /home/tom/Downloads/wallpapers/rocky_mountins.png
if [ -z "$1" ]; then
  echo "No argument provided"
  exit 1
fi

if [ "$1" == "1" ]; then
    swaybg -i /home/tom/Downloads/wallpapers/rocky_mountins.png
elif [ "$1" == "2" ]; then
    swaybg -i /home/tom/Downloads/wallpapers/van_goch.png
elif [ "$1" == "3" ]; then
    swaybg -i /home/tom/Downloads/wallpapers/weed.png
elif [ "$1" == "4" ]; then
    swaybg -i /home/tom/Downloads/wallpapers/montains_mosaic.png
fi


