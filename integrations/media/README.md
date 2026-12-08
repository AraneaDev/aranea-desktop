# Aranea media integration

Media controls are optional and use the host's native PipeWire/Pulse theme
interface. When `pavucontrol` or `pwvucontrol` is installed, the managed GTK
fragment is placed at `~/.config/aranea/media/pavucontrol.css`. When `mpv` or
`zathura` is installed, optional Straylight fragments are linked at
`~/.config/mpv/aranea.conf` and `~/.config/zathura/aranea`. Absent applications
are skipped and no persistent daemon is added.
