// Inert offscreen host of the production settings content, never the desktop.
import QtQuick
import Quickshell
import qs.Commons
import "plugins/araneadev.settings" as Settings

ShellRoot {
  id: harness
  // Capture variant supplied by the renderer.
  readonly property string fixture: Quickshell.env('ARANEA_SETTINGS_RENDER_FIXTURE')
  // Repository artwork, independent of live preferences.
  readonly property string artwork: Quickshell.env('ARANEA_SETTINGS_RENDER_ROOT') + '/backgrounds/'
  // Wait for images and fonts before grabbing.
  property int polls: 0
  // Font overrides apply after the theme singleton finishes loading.
  property bool fontPrepared: false
  // Report the offscreen render outcome to the parent process.
  function finish(ok, message) {
    console.log((ok ? 'SETTINGSRENDER OK ' : 'SETTINGSRENDER FAIL ') + message)
    Qt.quit()
  }
  // Visit actual content objects, including Flickable content.
  function collect(item, out) {
    var kids = item.data || item.children || []
    for (var i = 0; i < kids.length; i++) {
      out.push(kids[i])
      collect(kids[i], out)
    }
    if (item.contentItem && kids.indexOf(item.contentItem) < 0)
      collect(item.contentItem, out)
    return out
  }
  Settings.Settings {
    id: settingsEntry
    windowEnabled: false
    runner: function (argv, done) {
      harness.finish(false, 'unexpected process request: ' + argv[0])
    }
  }
  FloatingWindow {
    id: previewWindow
    implicitWidth: Number(Quickshell.env('ARANEA_SETTINGS_RENDER_WIDTH'))
    implicitHeight: Number(Quickshell.env('ARANEA_SETTINGS_RENDER_HEIGHT'))
    color: 'transparent'
    visible: true
    Settings.SettingsSurface {
      id: settingsSurface
      anchors.fill: parent
      root: settingsEntry
    }
  }
  Component.onCompleted: {
    Style.spacingScale = 1
    Style.spacingScaleWithFont = false
    settingsEntry.view = settingsSurface
    var state = {
      screensaver: {
        availability: 'available',
        catalogAvailable: true,
        selectedId: 'silk-journey',
        mode: 'single',
        choices: JSON.parse(Quickshell.env('ARANEA_SETTINGS_RENDER_SCREENSAVERS') || '{"scenes":[]}').scenes.map(function (scene) {
          return {
            id: scene.id,
            label: scene.label,
            description: scene.description,
            renderer: scene.renderer,
            thumbnail: scene.thumbnail ? Quickshell.env('ARANEA_SETTINGS_RENDER_ROOT') + '/' + scene.thumbnail : null,
            available: true,
            shuffleEligible: scene.renderer !== 'stock'
          }
        }),
        idle: {
          screensaverSeconds: 900,
          lockSeconds: 1200,
          stayAwake: false,
          screensaverOff: false,
          error: null
        },
        integration: {
          installed: true,
          reachable: true
        },
        session: {
          running: false,
          ready: false
        },
        error: null
      },
      display: {
        monitor: 'eDP-1',
        scale: 2,
        width: 3840,
        height: 2160,
        availability: 'available',
        persistenceSupport: 'supported',
        configuredScale: 2
      },
      motion: {
        configured: 'on',
        applied: 'on',
        application: 'applied',
        availability: 'available'
      },
      wallpaper: {
        activeId: 'day',
        availability: 'available'
      },
      wallpapers: [
        {
          id: 'day',
          label: 'Rain City',
          path: artwork + 'background-day.png',
          available: true
        },
        {
          id: 'night',
          label: 'Silent Vault',
          path: artwork + 'background-night.png',
          available: true
        }
      ],
      wallpapersAvailability: 'available',
      fonts: {
        uiFamily: 'Inter',
        technicalFamily: 'JetBrains Mono',
        families: ['Inter', 'IBM Plex Sans', 'Source Sans 3', 'JetBrains Mono'],
        monospaceFamilies: ['JetBrains Mono', 'JetBrains Mono NL'],
        availability: 'available'
      },
      schedule: {
        entries: [
          {
            time: '07:00',
            wallpaper: 'day'
          },
          {
            time: '21:00',
            wallpaper: 'night'
          }
        ],
        enabled: true,
        applied: true,
        availability: 'available',
        dawn: null,
        day: '07:00',
        dusk: null,
        night: '21:00'
      },
      integrations: [
        {
          id: 'session',
          status: 'inactive',
          availability: 'available'
        },
        {
          id: 'terminal',
          status: 'active',
          availability: 'available'
        }
      ],
      integrationsAvailability: 'available'
    }
    var sample = {
      state: state,
      notifications: {
        dnd: 'off',
        dndAvailability: 'available',
        quiet: 'scheduled',
        quietAvailability: 'available',
        window: '22:00-07:00',
        windowAvailability: 'available'
      },
      results: {},
      itemErrors: {}
    }
    var section = 'appearance'
    if (fixture === 'screensavers')
      section = 'screensavers'
    if (fixture === 'scaling') {
      section = 'display'
      state.display.scale = 2.666667
      state.display.configuredScale = 2.66667
      sample.results['display-scale'] = 'Applied · 2.666667 · saved'
    }
    if (fixture === 'dirty' || fixture === 'narrow')
      section = 'schedule'
    else if (fixture === 'integration-failed') {
      section = 'integrations'
      sample.results['integration:session'] = 'Failed'
      sample.itemErrors['integration:session'] = 'Could not activate session styling. Your existing files were preserved. Check the helper diagnostic, then retry.'
    } else if (fixture === 'notifications')
      section = 'notifications'
    else if (fixture === 'unavailable') {
      sample.state = {}
      sample.error = 'Desktop settings are unavailable. Check that the settings helper is installed, then Retry.'
    }
    if (settingsEntry.showcase(JSON.stringify(sample)) !== 'ok') {
      finish(false, 'fixture refused')
      return
    }
    settingsEntry.open(JSON.stringify({
      section: section
    }))
    if (fixture === 'dirty' || fixture === 'scaling') {
      var objects = collect(settingsSurface, [])
      for (var i = 0; i < objects.length; i++)
        if (fixture === 'scaling' && typeof objects[i].setScaleDraft === 'function')
          objects[i].setScaleDraft('2.667')
        else if (fixture === 'dirty' && typeof objects[i].setDraft === 'function')
          objects[i].setDraft(0, '07:00')
    }
  }
  Timer {
    interval: 100
    repeat: true
    running: true
    onTriggered: {
      harness.polls++
      var objects = harness.collect(settingsSurface, [])
      if (!harness.fontPrepared && harness.polls >= 3) {
        harness.fontPrepared = true
        var fontScale = Number(Quickshell.env('ARANEA_SETTINGS_RENDER_FONT_SCALE') || 1)
        Style.fontBaseSize = Math.round(Style.fontBaseSize * fontScale)
        var fonts = Object.assign({}, Style.fontOverrides)
        Object.keys(fonts).forEach(function (key) {
          fonts[key] = Math.round(Number(fonts[key]) * fontScale)
        })
        Style.fontOverrides = fonts
      }
      var loading = false
      for (var i = 0; i < objects.length; i++) {
        var item = objects[i]
        if (item.source === undefined || item.status === undefined || item.progress === undefined || !String(item.source))
          continue
        if (item.status === Image.Error) {
          stop()
          harness.finish(false, 'image did not load: ' + item.source)
          return
        }
        if (item.status !== Image.Ready)
          loading = true
      }
      if (!loading && harness.polls >= 10) {
        stop()
        if (!settingsSurface.grabToImage(function (result) {
          harness.finish(result.saveToFile(Quickshell.env('ARANEA_SETTINGS_RENDER_OUTPUT')), result.image.width + 'x' + result.image.height)
        }, Qt.size(settingsSurface.width, settingsSurface.height)))
          harness.finish(false, 'grabToImage refused')
      } else if (harness.polls > 300) {
        stop()
        harness.finish(false, 'images did not settle')
      }
    }
  }
}
