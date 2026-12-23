> **Note:** This project is no longer actively developed. The code and releases stay available.

# Trojan Oof

**Is there a backdoor in that free model?**

Models from the Roblox Toolbox can carry scripts that hand your game to a stranger: they load code from somebody else's asset, sell things to your players or send them to another game. Trojan Oof is a plugin for Roblox Studio that finds such scripts and tells you, in plain words, what they do.

![The window in dark and light, before and after a scan](docs/window.png)

<sub>The picture is drawn from the objects that the plugin makes, not taken in Studio.</sub>

## Install

1. Download `TrojanOof.lua` from the [newest release](https://github.com/z00mggwp/trojanoof/releases/latest).
2. In Studio, open the **Plugins** tab and click **Plugins Folder**. Put the file there.
3. Restart Studio and click **Trojan Oof** in the Plugins tab. Studio asks once whether the plugin may read and change scripts. It needs that.

The plugin is one file that you can read, and nothing in it is minified. Be careful with other "backdoor scanners" that you find on the internet: many are made to *use* backdoors, and some are malware themselves.

## Use

- **Scan the game** looks at every script. **Scan selection** looks only at what you selected.
- **Open line 12** shows you the place in the script.
- **Quarantine** switches the script off and moves it to a folder in ServerStorage. Ctrl+Z brings it back.
- When you insert a model with a dangerous script, the window opens by itself. You can switch that off.

## What it finds

| Dangerous | What it means |
| --- | --- |
| `require(1234567890)` | Runs code from somebody else's asset. The owner can change it at any time. |
| `"\114\101\113..."`, `"re".."quire"`, `"eriuqer"` | Hides a word so that you do not find it |
| `getfenv()["..."]` | Calls a function in a roundabout way |
| `loadstring(http:GetAsync(...))` | Downloads code and runs it |
| `loadstring` next to `OnServerEvent` | A player can run anything on your server |
| Code behind 100 spaces | You do not see it in the editor |
| `script:Clone()` into other objects | Spreads like a virus |
| Luraph, IronBrew, MoonSec | Made unreadable on purpose |
| `IsStudio()` in a script that does one of these | Behaves well while you test |

It also shows you things that can be fine, but that you should know about: purchases and teleports with a fixed number, Discord webhooks, scripts inside a Weld or a Decal, scripts without a name.

It reads the script the way Roblox does, so `require(123)` in a comment or in a text is no alarm.

## What it cannot do

- It knows tricks, not intentions. A new trick can get past it, and "nothing suspicious" is no promise.
- Some honest admin systems load their code by number. Trojan Oof reports that and gives you the link, so that you can look at who owns the asset.
- It does not look into the assets that a script loads. Only their owner decides what is in there.

## Command line

For Rojo projects and for GitHub Actions, with [Lune](https://github.com/lune-org/lune):

```sh
lune run oof game.rbxl model.rbxm src/
```

`oof.luau` is in the release too. It ends with 1 when it found something dangerous.

## Status

The rules, the command line and the plugin are tested in every change, the plugin with Lune's Roblox objects and a stand-in for Studio. If something looks or works differently in your Studio, please [tell me](https://github.com/z00mggwp/trojanoof/issues).

MIT. Not connected with Roblox Corporation.
