// HA View bridge: one script injected into the Home Assistant
// WebView. It subscribes to state_changed on the frontend's own
// WebSocket connection and pushes a snapshot plus deltas to Dart,
// and it carries Dart's requests (callWS, callApi, callService,
// subscriptions, camera snapshots) back over the same session.
// No credentials are involved: everything rides the signed-in
// frontend session the WebView already holds.
(function () {
  if (window.__haViewBridge) {
    window.__haViewBridge.ensure();
    return;
  }

  var generation = 0;
  var stateUnsubscribe = null;
  var themeTimer = null;
  var retryTimer = null;
  var subscriptions = {};
  var lastDarkMode = undefined;
  var lastConnected = false;

  function hass() {
    try {
      var root = document.querySelector('home-assistant');
      var h = root && root.hass;
      return h && h.connected === true ? h : null;
    } catch (e) {
      return null;
    }
  }

  function send(payload) {
    try {
      window.flutter_inappwebview.callHandler(
        'haViewBridge',
        JSON.stringify(payload)
      );
    } catch (e) {
      // Handler not registered yet (page raced ahead of Dart);
      // the next snapshot or retry re-sends current truth.
    }
  }

  function log(message) {
    send({ type: 'log', message: String(message) });
  }

  function trimState(s) {
    return {
      entity_id: s.entity_id,
      state: s.state,
      attributes: s.attributes || {},
      last_changed: s.last_changed,
      last_updated: s.last_updated,
    };
  }

  function darkMode(h) {
    try {
      var d = h.themes && h.themes.darkMode;
      return typeof d === 'boolean' ? d : null;
    } catch (e) {
      return null;
    }
  }

  function sendMeta(h) {
    var connected = !!h;
    var dark = h ? darkMode(h) : null;
    if (connected !== lastConnected || dark !== lastDarkMode) {
      lastConnected = connected;
      lastDarkMode = dark;
      send({ type: 'meta', connected: connected, darkMode: dark });
    }
  }

  function sendSnapshot(h) {
    var states = [];
    try {
      var all = Array.isArray(h.states)
        ? h.states
        : Object.keys(h.states || {}).map(function (k) {
            return h.states[k];
          });
      states = all.map(trimState);
    } catch (e) {
      log('snapshot failed: ' + e);
    }
    send({ type: 'snapshot', states: states, darkMode: darkMode(h) });
  }

  function onStateChanged(event) {
    try {
      var data = event && event.data;
      if (!data || !data.entity_id) return;
      send({
        type: 'state_changed',
        entityId: data.entity_id,
        newState: data.new_state ? trimState(data.new_state) : null,
      });
    } catch (e) {
      log('state_changed failed: ' + e);
    }
  }

  function detach() {
    generation++;
    if (stateUnsubscribe) {
      try {
        stateUnsubscribe();
      } catch (e) {}
      stateUnsubscribe = null;
    }
    Object.keys(subscriptions).forEach(function (id) {
      try {
        subscriptions[id]();
      } catch (e) {}
    });
    subscriptions = {};
    if (themeTimer) {
      clearInterval(themeTimer);
      themeTimer = null;
    }
    if (retryTimer) {
      clearInterval(retryTimer);
      retryTimer = null;
    }
  }

  function attach() {
    var h = hass();
    sendMeta(h);
    if (!h) {
      // Login page or frontend still booting: keep trying
      // until the signed-in frontend appears.
      if (!retryTimer) {
        retryTimer = setInterval(attach, 1000);
      }
      return;
    }
    if (retryTimer) {
      clearInterval(retryTimer);
      retryTimer = null;
    }
    if (stateUnsubscribe) return; // already attached
    var gen = generation;
    sendSnapshot(h);
    try {
      h.connection
        .subscribeEvents(onStateChanged, 'state_changed')
        .then(function (unsubscribe) {
          if (gen !== generation) {
            try {
              unsubscribe();
            } catch (e) {}
            return;
          }
          stateUnsubscribe = unsubscribe;
        })
        .catch(function (e) {
          log('state_changed subscribe failed: ' + e);
        });
      h.connection.addEventListener('disconnected', function () {
        if (gen !== generation) return;
        detach();
        sendMeta(null);
        retryTimer = setInterval(attach, 1000);
      });
    } catch (e) {
      log('attach failed: ' + e);
    }
    if (!themeTimer) {
      themeTimer = setInterval(function () {
        sendMeta(hass());
      }, 5000);
    }
  }

  function respond(id, result) {
    send({ type: 'response', id: id, result: result === undefined ? null : result });
  }

  function respondError(id, error) {
    var message = 'request failed';
    try {
      message =
        (error && (error.message || error.code)) || String(error || message);
    } catch (e) {}
    send({ type: 'response', id: id, error: String(message) });
  }

  function request(id, msgJson) {
    var h = hass();
    if (!h) {
      respondError(id, 'not_connected');
      return;
    }
    var msg;
    try {
      msg = JSON.parse(msgJson);
    } catch (e) {
      respondError(id, 'bad_request');
      return;
    }
    h.connection
      .sendMessagePromise(msg)
      .then(function (result) {
        respond(id, result);
      })
      .catch(function (e) {
        respondError(id, e);
      });
  }

  function callApi(id, method, path, dataJson) {
    var h = hass();
    if (!h) {
      respondError(id, 'not_connected');
      return;
    }
    var data = null;
    try {
      data = dataJson ? JSON.parse(dataJson) : null;
    } catch (e) {
      respondError(id, 'bad_request');
      return;
    }
    h.callApi(method, path, data)
      .then(function (result) {
        respond(id, result);
      })
      .catch(function (e) {
        respondError(id, e);
      });
  }

  function callService(id, domain, service, dataJson, targetJson, returnResponse) {
    var h = hass();
    if (!h) {
      respondError(id, 'not_connected');
      return;
    }
    var data = {};
    var target = undefined;
    try {
      data = dataJson ? JSON.parse(dataJson) : {};
      target = targetJson ? JSON.parse(targetJson) : undefined;
    } catch (e) {
      respondError(id, 'bad_request');
      return;
    }
    h.callService(domain, service, data, target, false, !!returnResponse)
      .then(function (result) {
        respond(id, result);
      })
      .catch(function (e) {
        respondError(id, e);
      });
  }

  function subscribe(id, msgJson) {
    var h = hass();
    if (!h) {
      send({ type: 'subscription_error', id: id, error: 'not_connected' });
      return;
    }
    var msg;
    try {
      msg = JSON.parse(msgJson);
    } catch (e) {
      send({ type: 'subscription_error', id: id, error: 'bad_request' });
      return;
    }
    h.connection
      .subscribeMessage(function (message) {
        send({ type: 'subscription', id: id, message: message });
      }, msg)
      .then(function (unsubscribe) {
        subscriptions[id] = unsubscribe;
      })
      .catch(function (e) {
        send({
          type: 'subscription_error',
          id: id,
          error: String((e && e.message) || e),
        });
      });
  }

  function unsubscribe(id) {
    if (subscriptions[id]) {
      try {
        subscriptions[id]();
      } catch (e) {}
      delete subscriptions[id];
    }
  }

  // Camera thumbnail: same-origin fetch of the entity_picture
  // URL, downscaled on a canvas to a JPEG data URL (ported
  // from the old camera poller script).
  function snapshot(id, pictureUrl) {
    var url;
    try {
      url = new URL(pictureUrl, window.location.origin).href;
    } catch (e) {
      respond(id, null);
      return;
    }
    fetch(url, { credentials: 'same-origin' })
      .then(function (r) {
        return r.ok ? r.blob() : null;
      })
      .then(function (blob) {
        if (!blob) throw new Error('bad');
        return createImageBitmap(blob).catch(function () {
          return new Promise(function (res, rej) {
            var img = new Image();
            img.onload = function () {
              res(img);
            };
            img.onerror = rej;
            img.src = URL.createObjectURL(blob);
          });
        });
      })
      .then(function (src) {
        var scale = Math.min(1, 480 / (src.width || 480));
        var c = document.createElement('canvas');
        c.width = Math.max(1, Math.round((src.width || 480) * scale));
        c.height = Math.max(1, Math.round((src.height || 480) * scale));
        c.getContext('2d').drawImage(src, 0, 0, c.width, c.height);
        if (src.close) src.close();
        respond(id, c.toDataURL('image/jpeg', 0.7));
      })
      .catch(function () {
        respond(id, null);
      });
  }

  window.__haViewBridge = {
    ensure: attach,
    detach: detach,
    request: request,
    callApi: callApi,
    callService: callService,
    subscribe: subscribe,
    unsubscribe: unsubscribe,
    snapshot: snapshot,
  };
  attach();
})();
