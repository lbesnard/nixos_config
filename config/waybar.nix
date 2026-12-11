{
  pkgs,
  lib,
  host,
  config,
  ...
}:

let
  betterTransition = "all 0.3s cubic-bezier(.55,-0.68,.48,1.682)";
  inherit (import ../hosts/${host}/variables.nix) clock24h;
in
with lib;
{
  # Configure & Theme Waybar
  programs.waybar = {
    enable = true;
    package = pkgs.waybar;
    settings = [
      {
        layer = "top";
        position = "top";
        modules-center = [ "hyprland/workspaces" ];
        modules-left = [
          "custom/startmenu"
          "hyprland/window"
          "pulseaudio"
          "backlight"
          "cpu"
          "memory"
          "network"
          "disk"
          "idle_inhibitor"
          "hyprland/language"
        ];
        modules-right = [
          "custom/hyprbindings"
          "custom/notification"
          "custom/exit"
          "battery"
          "tray"
          "clock"
        ];

        "hyprland/workspaces" = {
          format = "{name} {windows}";
          format-window-separator = "";
          window-rewrite-default = "";
          window-rewrite = {
            "class<firefox>" = "";
            "class<brave-browser>" = "";
            "class<[Cc]hromium.*>" = "";
            "class<com.mitchellh.ghostty>" = "";
            "class<alacritty>" = "";
            "class<kitty>" = "";
            "class<[Ss]lack>" = "";
            "class<[Zz]oom.*>" = "";
            "class<discord>" = "";
            "class<[Ww]asistlos.*>" = "";
            "class<[Jj]oplin.*>" = "";
            "class<[Aa]pp[Ff]lowy.*>" = "";
            "class<[Nn]extcloud.*>" = "";
            "class<[Ss]potify.*>" = "";
            "class<vlc>" = "";
            "class<mpv>" = "";
            "class<[Ss]hotcut.*>" = "";
            "class<[Hh]and[Bb]rake.*|fr.handbrake.*>" = "";
            "class<audacity>" = "";
            "class<kazam>" = "";
            "class<com.obsproject.Studio>" = "";
            "class<darktable>" = "";
            "class<[Dd]igikam.*>" = "";
            "class<[Rr]aw[Tt]herapee.*>" = "";
            "class<[Cc]heese.*>" = "";
            "class<[Hh]ugin.*>" = "";
            "class<[Gg]imp.*>" = "";
            "class<[Ii]nkscape.*|org.inkscape.*>" = "";
            "class<krita|org.kde.krita>" = "";
            "class<imv|qimgv>" = "";
            "class<[Ss]office.*|libreoffice.*>" = "";
            "class<[Cc]alibre.*>" = "";
            "class<koreader>" = "";
            "class<anki>" = "";
            "class<evince|org.gnome.Evince>" = "";
            "class<keepassxc|org.keepassxc.*>" = "";
            "class<[Aa]uthenticator.*>" = "";
            "class<pavucontrol>" = "";
            "class<[Vv]irt-manager.*>" = "";
            "class<[Vv]irtual[Bb]ox.*>" = "";
            "class<gparted|org.gnome.GParted>" = "";
            "class<gnome-disks|org.gnome.DiskUtility>" = "";
            "class<[Tt]hunar>" = "";
            "class<[Ff]ile-roller|org.gnome.FileRoller>" = "";
            "class<[Ww]ireshark.*>" = "";
            "class<filezilla>" = "";
            "class<[Tt]ransmission.*>" = "";
            "class<scrcpy>" = "";
            "class<neovide>" = "";
            "class<x2goclient>" = "";
            "class<[Rr]etro[Aa]rch.*>" = "";
            "class<steam>" = "";
            "class<ncview>" = "";
            "class<seahorse|org.gnome.Seahorse>" = "";
            "class<wdisplays>" = "";
            "class<rpi-imager.*|usbimager>" = "";
            "title<.*[Yy]ou[Tt]ube.*>" = "";
          };
          on-scroll-up = "hyprctl dispatch workspace e+1";
          on-scroll-down = "hyprctl dispatch workspace e-1";
        };
        "clock" = {
          format = if clock24h == true then '' {:L%H:%M}'' else '' {:L%I:%M %p}'';
          tooltip = true;
          tooltip-format = "<big>{:%A, %d.%B %Y }</big>\n<tt><small>{calendar}</small></tt>";
        };
        "hyprland/window" = {
          max-length = 22;
          separate-outputs = false;
          rewrite = {
            "" = " 🙈 No Windows? ";
          };
        };
        "hyprland/language" = {
          interval = 1;
          format = "{}";
          format-en = "au";
          format-fr = "fr";
          format-no = "no";
          keyboard-name = "at-translated-set-2-keyboard";
        };
        "memory" = {
          interval = 5;
          format = " {}%";
          tooltip = true;
        };
        "cpu" = {
          interval = 5;
          format = " {usage:2}%";
          tooltip = true;
        };
        "disk" = {
          interval = 30;
          format = " {percentage_used}%";
          tooltip = true;
          tooltip-format = "{used} used out of {total} ({percentage_used}%)";
        };
        "network" = {
          interval = 2;
          format-alt = "{ifname}: {ipaddr}/{cidr}";
          format-icons = [
            "󰤯"
            "󰤟"
            "󰤢"
            "󰤥"
            "󰤨"
          ];
          format-ethernet = "󰁑 {bandwidthDownBytes}  {bandwidthUpBytes}";
          format-wifi = "{icon} {bandwidthDownBytes}  {bandwidthUpBytes}";
          format-disconnected = "󰤮";
          tooltip = true;
          tooltip-format = "{ifname}: {ipaddr}/{cidr}";
        };
        "tray" = {
          spacing = 12;
        };
        "pulseaudio" = {
          format = "{icon} {volume}% {format_source}";
          format-bluetooth = "{volume}% {icon} {format_source}";
          format-bluetooth-muted = " {icon} {format_source}";
          format-muted = " {format_source}";
          format-source = " {volume}%";
          format-source-muted = "";
          format-icons = {
            headphone = "";
            hands-free = "";
            headset = "";
            phone = "";
            portable = "";
            car = "";
            default = [
              ""
              ""
              ""
            ];
          };
          on-click = "sleep 0.1 && pavucontrol";
        };
        "backlight" = {
          format = "{icon} {percent}%";
          format-icons = [
            "󰃞"
            "󰃟"
            "󰃠"
          ];
          on-scroll-up = "brightnessctl set +5%";
          on-scroll-down = "brightnessctl set 5%-";
        };
        "custom/exit" = {
          tooltip = false;
          format = "";
          on-click = "sleep 0.1 && wlogout";
        };
        "custom/startmenu" = {
          tooltip = false;
          format = "";
          # exec = "rofi -show drun";
          on-click = "sleep 0.1 && rofi-launcher";
        };
        "custom/hyprbindings" = {
          tooltip = false;
          format = "󱕴";
          on-click = "sleep 0.1 && list-hypr-bindings";
        };
        "idle_inhibitor" = {
          format = "{icon}";
          format-icons = {
            activated = "";
            deactivated = "";
          };
          tooltip = "true";
        };
        "custom/notification" = {
          tooltip = false;
          format = "{icon} {}";
          format-icons = {
            notification = "<span foreground='red'><sup></sup></span>";
            none = "";
            dnd-notification = "<span foreground='red'><sup></sup></span>";
            dnd-none = "";
            inhibited-notification = "<span foreground='red'><sup></sup></span>";
            inhibited-none = "";
            dnd-inhibited-notification = "<span foreground='red'><sup></sup></span>";
            dnd-inhibited-none = "";
          };
          return-type = "json";
          exec-if = "which swaync-client";
          exec = "swaync-client -swb";
          on-click = "sleep 0.1 && task-waybar";
          escape = true;
        };
        "battery" = {
          states = {
            warning = 30;
            critical = 15;
          };
          format = "{icon} {capacity}%";
          format-charging = "󰂄 {capacity}%";
          format-plugged = "󱘖 {capacity}%";
          format-icons = [
            "󰁺"
            "󰁻"
            "󰁼"
            "󰁽"
            "󰁾"
            "󰁿"
            "󰂀"
            "󰂁"
            "󰂂"
            "󰁹"
          ];
          on-click = "";
          tooltip = false;
        };
      }
    ];
    style = concatStrings [
      ''
        * {
          font-family: JetBrainsMono Nerd Font Mono;
          font-size: 16px;
          border-radius: 0px;
          border: none;
          min-height: 0px;
        }
        window#waybar {
          background: rgba(0,0,0,0);
        }
        #workspaces {
          color: #${config.lib.stylix.colors.base00};
          background: #${config.lib.stylix.colors.base01};
          margin: 4px 4px;
          padding: 5px 5px;
          border-radius: 16px;
        }
        #workspaces button {
          font-weight: bold;
          padding: 0px 5px;
          margin: 0px 3px;
          border-radius: 16px;
          color: #${config.lib.stylix.colors.base00};
          background: linear-gradient(45deg, #${config.lib.stylix.colors.base08}, #${config.lib.stylix.colors.base0D});
          opacity: 0.5;
          transition: ${betterTransition};
        }
        #workspaces button.active {
          font-weight: bold;
          padding: 0px 5px;
          margin: 0px 3px;
          border-radius: 16px;
          color: #${config.lib.stylix.colors.base00};
          background: linear-gradient(45deg, #${config.lib.stylix.colors.base08}, #${config.lib.stylix.colors.base0D});
          transition: ${betterTransition};
          opacity: 1.0;
          min-width: 40px;
        }
        #workspaces button:hover {
          font-weight: bold;
          border-radius: 16px;
          color: #${config.lib.stylix.colors.base00};
          background: linear-gradient(45deg, #${config.lib.stylix.colors.base08}, #${config.lib.stylix.colors.base0D});
          opacity: 0.8;
          transition: ${betterTransition};
        }
        tooltip {
          background: #${config.lib.stylix.colors.base00};
          border: 1px solid #${config.lib.stylix.colors.base08};
          border-radius: 12px;
        }
        tooltip label {
          color: #${config.lib.stylix.colors.base08};
        }
        #window, #pulseaudio, #backlight, #cpu, #memory, #network, #disk, #idle_inhibitor, #language {
          font-weight: bold;
          margin: 4px 0px;
          margin-left: 7px;
          padding: 0px 18px;
          background: #${config.lib.stylix.colors.base04};
          color: #${config.lib.stylix.colors.base00};
          border-radius: 24px 10px 24px 10px;
        }
        #custom-startmenu {
          color: #${config.lib.stylix.colors.base0B};
          background: #${config.lib.stylix.colors.base02};
          font-size: 28px;
          margin: 0px;
          padding: 0px 30px 0px 15px;
          border-radius: 0px 0px 40px 0px;
        }
        #custom-hyprbindings, #battery,
        #custom-notification, #tray, #custom-exit {
          font-weight: bold;
          background: #${config.lib.stylix.colors.base0F};
          color: #${config.lib.stylix.colors.base00};
          margin: 4px 0px;
          margin-right: 7px;
          border-radius: 10px 24px 10px 24px;
          padding: 0px 18px;
        }
        #clock {
          font-weight: bold;
          color: #0D0E15;
          background: linear-gradient(90deg, #${config.lib.stylix.colors.base0E}, #${config.lib.stylix.colors.base0C});
          margin: 0px;
          padding: 0px 15px 0px 30px;
          border-radius: 0px 0px 0px 40px;
        }
      ''
    ];
  };
}
