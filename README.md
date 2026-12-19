# Blocky HASS theme

A square-cornered theme for Home Assistant, based on the stylesheets I use for my own projects. It includes coordinated color variants and light and dark palettes.

| Light mode                                                                                        | Dark mode                                                                                       |
| ------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| ![Light mode](https://github.com/PixNyb/hass-theme-blocky/blob/main/docs/img/light1.png?raw=true) | ![Dark mode](https://github.com/PixNyb/hass-theme-blocky/blob/main/docs/img/dark1.png?raw=true) |
| ![Light mode](https://github.com/PixNyb/hass-theme-blocky/blob/main/docs/img/light2.png?raw=true) | ![Dark mode](https://github.com/PixNyb/hass-theme-blocky/blob/main/docs/img/dark2.png?raw=true) |
| ![Light mode](https://github.com/PixNyb/hass-theme-blocky/blob/main/docs/img/light3.png?raw=true) | ![Dark mode](https://github.com/PixNyb/hass-theme-blocky/blob/main/docs/img/dark3.png?raw=true) |

## Usage

### Optional enhancements

[UI eXtension](https://uix.lf.technology) 9.0.0 or later, with Home Assistant 2026.11.0 or later, enables additional layout and custom-card styles. The theme's colors, square corners, and standard Home Assistant controls work without UIX.

### Theme variants and modes

The theme file provides eight selectable variants: **Blocky** (blue), **Blocky Red**, **Blocky Green**, **Blocky Purple**, **Blocky Yellow**, **Blocky Orange**, **Blocky Pink**, and **Blocky Teal**. Each variant has coordinated primary, accent, tertiary, and quaternary colors, with separate light and dark palettes. Home Assistant applies the palette for the theme mode selected in your profile.

### Home Assistant Marketplace (2026.11 and newer)

[![Open your Home Assistant instance and open a repository in the Marketplace.](https://my.home-assistant.io/badges/marketplace_repository.svg)](https://my.home-assistant.io/redirect/marketplace_repository/?owner=PixNyb&repository=hass-theme-blocky&category=theme)

The built-in [Marketplace](https://www.home-assistant.io/integrations/marketplace/) replaces HACS starting with Home Assistant 2026.11. To install Blocky:

1. Go to **Settings** > **Marketplace**.
2. Search for **Blocky**. If it is not listed, select **Add from link** in the upper-right corner.
3. Enter `https://github.com/PixNyb/hass-theme-blocky`. If asked, choose **Theme** and add the repository. The Marketplace may ask you to connect a GitHub account.
4. Open the Blocky repository and select **Install**.

The Marketplace installs and reloads the theme automatically. If you already used HACS, Home Assistant migrates your installed repositories when it starts after upgrading to 2026.11; you do not need to install HACS separately.

### Legacy HACS (Home Assistant 2026.10 and older)

1. Open **HACS** and select the options menu in the upper-right corner.
2. Select **Custom repositories**.
3. Add `https://github.com/PixNyb/hass-theme-blocky` and choose **Theme** as the type.
4. Select **Add**, find **Blocky**, and install it.
5. If the theme does not appear, run the `frontend.reload_themes` action as described under [Manual installation](#manual).

### Manual

1. Download [`themes/blocky.yaml`](https://raw.githubusercontent.com/PixNyb/hass-theme-blocky/main/themes/blocky.yaml).
2. Place it in the `themes` directory in your Home Assistant configuration folder.
3. Make sure your `configuration.yaml` contains the following. If it already has a `frontend:` section, add the `themes:` line under it rather than creating a second section:
    ```yaml
    frontend:
      themes: !include_dir_merge_named themes
    ```
4. Run the `frontend.reload_themes` action from **Settings** > **Tools** > **Actions**. A restart is not required.

### Enabling the theme

#### Individually

1. Open your Home Assistant profile.
2. Under **Themes**, select the Blocky variant you want to use.

#### Globally

1. Go to **Settings** > **Tools** > **Actions**.
2. Search for and select **Home Assistant frontend: Set theme**.
3. Select the Blocky variant you want to use, then select **Perform action**.

This sets the default theme. A theme selected in an individual user's profile takes precedence for that user.
