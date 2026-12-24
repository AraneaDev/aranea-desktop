// The bar as plugins see it: one API object per plugin, mirroring the bar's
// look, and the record of which click targets and popouts each plugin owns,
// so one plugin can never touch another's.
import QtQuick
import qs.Ui

Item {
  id: apis
  visible: false

  // The bar (Bar.qml).
  required property var bar
  // Plugin bar API objects keyed by plugin id, created lazily by pluginBarApiFor.
  property var pluginBarApis: ({})
  // Records {target, pluginId, clickTarget, popout} of bar objects claimed by plugins.
  readonly property var pluginObjectOwners: new Map()
  // Coalesces registrations and layout changes into one refresh per event-loop turn.
  property bool pluginBarApiSyncQueued: false
  Component {
    id: pluginBarApiComponent
    PluginBarApi {
      // The bar's full thickness, slab inset included.
      property int barExtent: 0
      // Omarchy's panels and popup cards clear the bar by this, so they
      // stay off the slab's inset as well as the slab.
      function barSizeFor(screenName) {
        return barExtent > 0 ? barExtent : barSize
      }
    }
  }

  // Bind a plugin API object's appearance properties to the bar's, then sync its object views.
  function bindPluginBarApi(api) {
    if (!api)
      return
    api.foreground = Qt.binding(function () {
      return bar.foreground
    })
    api.barForeground = Qt.binding(function () {
      return bar.barForeground
    })
    api.background = Qt.binding(function () {
      return bar.background
    })
    api.urgent = Qt.binding(function () {
      return bar.urgent
    })
    api.fontFamily = Qt.binding(function () {
      return bar.fontFamily
    })
    api.position = Qt.binding(function () {
      return bar.position
    })
    api.vertical = Qt.binding(function () {
      return bar.vertical
    })
    api.barSize = Qt.binding(function () {
      return bar.barSize
    })
    api.barExtent = Qt.binding(function () {
      return bar.surfaceSize
    })
    api.transparent = Qt.binding(function () {
      return bar.transparent
    })
    api.foregroundAnimationEnabled = Qt.binding(function () {
      return bar.foregroundAnimationEnabled
    })
    // Bind only what this Omarchy's PluginBarApi declares.
    if ("barHidden" in api)
      api.barHidden = Qt.binding(function () {
        return bar.barHidden
      })
    if ("sessionLocked" in api)
      api.sessionLocked = Qt.binding(function () {
        return bar.sessionLocked
      })
    apis.syncPluginBarApiObjects(api)
  }

  // Refresh a plugin API's view of the popout, its own click targets and the layout; a foreign popout shows as a marker.
  function syncPluginBarApiObjects(api, layoutSnapshot) {
    if (!api)
      return
    api.activePopout = apis.pluginOwnsBarObject(api.pluginId, bar.activePopout) ? bar.activePopout : (bar.activePopout ? api.foreignPopoutMarker : null)
    api.clickTargets = apis.pluginClickTargets(api.pluginId)
    // Click registrations also refresh this facade. Preserve an equal
    // layout so tray bucket bindings do not rebuild their own delegates
    // while those delegates are registering or unregistering click targets.
    var snapshot = layoutSnapshot !== undefined ? layoutSnapshot : JSON.stringify(bar.layoutConfig || {})
    if (JSON.stringify(api.layoutConfig) !== snapshot)
      api.layoutConfig = JSON.parse(snapshot)
  }

  // Ownership record for a bar object, or null when no plugin claimed it.
  function pluginObjectRecord(target) {
    return target ? (pluginObjectOwners.get(target) || null) : null
  }

  // Claim target for a plugin in a role (clickTarget or popout); false when another plugin owns it.
  function markPluginObject(pluginId, target, role) {
    var key = String(pluginId || "")
    if (!key || !target)
      return false
    var record = apis.pluginObjectRecord(target)
    if (record && record.pluginId !== key)
      return false
    if (!record) {
      record = {
        target: target,
        pluginId: key,
        clickTarget: false,
        popout: false
      }
      pluginObjectOwners.set(target, record)
    }
    record[role] = true
    return true
  }

  // Drop a plugin's role on target, removing the record once no role is left.
  function unmarkPluginObject(pluginId, target, role) {
    var key = String(pluginId || "")
    var record = apis.pluginObjectRecord(target)
    if (!record || record.pluginId !== key)
      return
    record[role] = false
    if (!record.clickTarget && !record.popout)
      pluginObjectOwners.delete(target)
  }

  // Whether target is claimed by the given plugin.
  function pluginOwnsBarObject(pluginId, target) {
    var record = target ? apis.pluginObjectRecord(target) : null
    return !!record && record.pluginId === String(pluginId || "")
  }

  // The registered click targets owned by one plugin.
  function pluginClickTargets(pluginId) {
    var out = []
    for (let i = 0; i < bar.clicks.clickTargets.length; i++) {
      let target = bar.clicks.clickTargets[i]
      if (apis.pluginOwnsBarObject(pluginId, target))
        out.push(target)
    }
    return out
  }

  // Coalesce API refreshes while a burst of widgets registers its objects.
  function schedulePluginBarApiSync(): void {
    if (pluginBarApiSyncQueued)
      return
    pluginBarApiSyncQueued = true
    Qt.callLater(apis.syncAllPluginBarApiObjects)
  }

  // Refresh every API using one serialized layout snapshot.
  function syncAllPluginBarApiObjects(): void {
    pluginBarApiSyncQueued = false
    var layoutSnapshot = JSON.stringify(bar.layoutConfig || {})
    for (let id in pluginBarApis) {
      let api = pluginBarApis[id]
      if (api)
        apis.syncPluginBarApiObjects(api, layoutSnapshot)
    }
  }

  // Register a click target on behalf of a plugin, if it can claim it.
  function registerPluginClickTarget(pluginId, target) {
    if (!apis.markPluginObject(pluginId, target, "clickTarget"))
      return
    bar.clicks.registerClickTarget(target)
  }

  // Unregister a plugin's click target, only if that plugin owns it.
  function unregisterPluginClickTarget(pluginId, target) {
    if (!apis.pluginOwnsBarObject(pluginId, target))
      return
    bar.clicks.unregisterClickTarget(target)
    apis.unmarkPluginObject(pluginId, target, "clickTarget")
  }

  // Open a popout on behalf of a plugin, if it can claim the owner.
  function requestPluginPopout(pluginId, owner) {
    if (!apis.markPluginObject(pluginId, owner, "popout"))
      return
    bar.requestPopout(owner)
    apis.syncPluginBarApiObjects(pluginBarApis[String(pluginId || "")])
  }

  // Release a plugin's popout, only if that plugin owns it.
  function releasePluginPopout(pluginId, owner) {
    if (!apis.pluginOwnsBarObject(pluginId, owner))
      return
    bar.releasePopout(owner)
    apis.unmarkPluginObject(pluginId, owner, "popout")
    apis.syncPluginBarApiObjects(pluginBarApis[String(pluginId || "")])
  }

  // Get or create the bar API for a plugin id, refreshing its shell facade; null for an empty id.
  function pluginBarApiFor(pluginId, moduleName, registered) {
    var key = String(pluginId || "")
    if (!key)
      return null

    var pluginShell = null
    if (registered && bar.shell && typeof bar.shell.pluginShellForId === "function") {
      // Only the trusted built-in bar receives ShellRoot and can request a
      // service-capable facade for the widget it is instantiating.
      pluginShell = bar.shell.pluginShellForId(moduleName)
    } else if (bar.shell && typeof bar.shell.pluginShellForBarEntry === "function") {
      // Replacement bars receive a service-less entry facade. Giving an
      // untrusted bar a generic facade factory would let it retrieve another
      // third-party plugin's live service object.
      pluginShell = bar.shell.pluginShellForBarEntry(key, moduleName)
    }

    if (pluginBarApis[key]) {
      pluginBarApis[key].shell = pluginShell
      return pluginBarApis[key]
    }

    var api = pluginBarApiComponent.createObject(null, {
      pluginId: key,
      moduleName: String(moduleName || ""),
      shell: pluginShell,
      _showTooltip: function (target, text) {
        bar.tooltip.showTooltip(target, text)
      },
      _hideTooltip: function (target) {
        bar.tooltip.hideTooltip(target)
      },
      _registerClickTarget: function (target) {
        apis.registerPluginClickTarget(key, target)
      },
      _unregisterClickTarget: function (target) {
        apis.unregisterPluginClickTarget(key, target)
      },
      _requestPopout: function (owner) {
        apis.requestPluginPopout(key, owner)
      },
      _releasePopout: function (owner) {
        apis.releasePluginPopout(key, owner)
      },
      _switchPanelFrom: function (owner, direction) {
        return bar.panels.switchPanelFrom(owner, direction)
      },
      _targetBelongsToWindow: function (target, window) {
        return bar.targetBelongsToWindow(target, window)
      },
      _moduleWidgets: function (requestedId) {
        return String(requestedId || "") === String(moduleName || "") ? bar.panels.moduleWidgets(moduleName) : []
      },
      _run: function (command) {
        bar.run(command)
      },
      _setCenterHoverRevealSuppressed: function (value) {
        bar.centerHoverRevealSuppressed = !!value
      }
    })
    if (!api)
      return null
    apis.bindPluginBarApi(api)

    var next = ({})
    for (let id in pluginBarApis)
      next[id] = pluginBarApis[id]
    next[key] = api
    pluginBarApis = next
    return api
  }

  // Whether any module slot still uses the plugin API with this id.
  function pluginBarApiUsed(pluginId: string): bool {
    for (let i = 0; i < bar.moduleSlots.length; i++) {
      let slot = bar.moduleSlots[i]
      if (slot && slot.pluginApiId === pluginId)
        return true
    }
    return false
  }

  // Unregister and forget every click target and popout a plugin owns.
  function releasePluginObjects(pluginId) {
    var owned = Array.from(pluginObjectOwners.values())
    for (let i = 0; i < owned.length; i++) {
      let record = owned[i]
      if (!record || record.pluginId !== pluginId)
        continue
      if (record.clickTarget)
        bar.clicks.unregisterClickTarget(record.target)
      if (record.popout && bar.activePopout === record.target)
        bar.releasePopout(record.target)
      pluginObjectOwners.delete(record.target)
    }
  }

  // Destroy plugin APIs no slot uses any more, releasing their objects.
  function prunePluginBarApis(): void {
    var next = ({})
    for (let id in pluginBarApis) {
      let api = pluginBarApis[id]
      if (apis.pluginBarApiUsed(id)) {
        next[id] = api
        continue
      }
      apis.releasePluginObjects(id)
      if (api && typeof api.destroy === "function")
        api.destroy()
    }
    pluginBarApis = next
  }

  // Forgets every plugin, when the bar goes away.
  function releaseAll(): void {
    for (let id in pluginBarApis) {
      apis.releasePluginObjects(id)
      if (pluginBarApis[id] && typeof pluginBarApis[id].destroy === "function")
        pluginBarApis[id].destroy()
    }
    pluginBarApis = ({})
  }

  Connections {
    target: apis.bar
    function onActivePopoutChanged() {
      apis.schedulePluginBarApiSync()
    }
    function onClickTargetsChanged() {
      apis.schedulePluginBarApiSync()
    }
    function onLayoutConfigChanged() {
      apis.schedulePluginBarApiSync()
    }
    function onModuleSlotsChanged() {
      Qt.callLater(apis.prunePluginBarApis)
    }
  }
}
