// What every card needs of its host: JSON-RPC 2.0 over postMessage, as the MCP Apps specification
// (2026-01-26) has it. Put into each page when Tore is compiled (Tore.Mcp.Cards).
var Card = (function () {
  "use strict";
  var host = window.parent, nextId = 1, pending = {}, options = null, context = {};

  function post(message) { message.jsonrpc = "2.0"; host.postMessage(message, "*"); }
  function request(method, params) {
    return new Promise(function (resolve, reject) {
      var id = nextId++;
      pending[id] = { resolve: resolve, reject: reject };
      post({ id: id, method: method, params: params || {} });
    });
  }

  // A tool of Tore's: what it answered, or a rejection when it refused or can't be reached.
  function call(name, args) {
    return request("tools/call", { name: name, arguments: args || {} }).then(function (result) {
      if (!result || result.isError || !result.structuredContent) throw new Error(name + " refused");
      return result.structuredContent;
    });
  }

  function applyContext(changed) {
    if (!changed) return;
    Object.keys(changed).forEach(function (key) { context[key] = changed[key]; });
    var root = document.documentElement, styles = changed.styles || {}, variables = styles.variables || {};
    if (changed.theme) root.setAttribute("data-theme", changed.theme);
    Object.keys(variables).forEach(function (name) {
      if (name.indexOf("--") === 0 && typeof variables[name] === "string") root.style.setProperty(name, variables[name]);
    });
    if (styles.css && typeof styles.css.fonts === "string" && !document.getElementById("host-fonts")) {
      var sheet = document.createElement("style");
      sheet.id = "host-fonts";
      sheet.textContent = styles.css.fonts;
      document.head.appendChild(sheet);
    }
    var safe = changed.safeAreaInsets;
    if (safe) ["top", "right", "bottom", "left"].forEach(function (side) {
      root.style.setProperty("--safe-" + side, (safe[side] || 0) + "px");
    });
    if (options.onContext) options.onContext(context);
  }

  // Claude asking the open card to read again (a view's own tools, from the specification's draft).
  function answerOwnTool(params) {
    var own = options.refreshTool;
    function said(text, isError) { return { content: [{ type: "text", text: text }], isError: !!isError }; }
    if (!own || params.name !== own.name) return Promise.resolve(said("This card has no tool named " + params.name + ".", true));
    return options.refresh().then(
      function () { return said("The card shows it as it stands now."); },
      function () { return said("The card couldn't reach Tore; it shows what it showed.", true); });
  }

  window.addEventListener("message", function (event) {
    var message = event.data;
    if (event.source !== host || !message || message.jsonrpc !== "2.0") return;

    if (message.method === undefined) {
      var waiting = pending[message.id];
      if (!waiting) return;
      delete pending[message.id];
      if (message.error) waiting.reject(message.error); else waiting.resolve(message.result);
      return;
    }

    var params = message.params || {}, asked = message.id !== undefined;
    function answer(result) { if (asked) post({ id: message.id, result: result }); }
    switch (message.method) {
      case "ui/notifications/tool-result":
        if (params.isError || !params.structuredContent) options.onFailed(); else options.onResult(params.structuredContent);
        break;
      case "ui/notifications/tool-cancelled": options.onFailed(); break;
      case "ui/notifications/host-context-changed": applyContext(params); break;
      case "tools/list": answer({ tools: options.refreshTool ? [options.refreshTool] : [] }); break;
      case "tools/call": answerOwnTool(params).then(answer); break;
      case "ui/resource-teardown":
      case "ping": answer({}); break;
      default: if (asked) post({ id: message.id, error: { code: -32601, message: "Method not found" } });
    }
  });

  // options: name, onResult(data), onFailed(), refresh() → promise, refreshTool, onContext(context).
  function start(given) {
    options = given;
    // An old card in the chat was drawn from the result it was made with: read again on coming back.
    function again() { if (!document.hidden) options.refresh().catch(function () {}); }
    document.addEventListener("visibilitychange", again);
    window.addEventListener("focus", again);

    new ResizeObserver(function () {
      var box = document.documentElement.getBoundingClientRect();
      post({ method: "ui/notifications/size-changed", params: { width: Math.ceil(box.width), height: Math.ceil(box.height) } });
    }).observe(document.documentElement);

    request("ui/initialize", {
      appInfo: { name: options.name, version: "1.0.0" },
      appCapabilities: { tools: {}, availableDisplayModes: ["inline", "fullscreen"] },
      protocolVersion: "2026-01-26"
    }).then(function (result) {
      applyContext(result && result.hostContext);
      post({ method: "ui/notifications/initialized", params: {} });
    }, options.onFailed);
  }

  // An element. Text from Tore goes in as text, never as markup.
  function h(tag, attrs) {
    var svg = tag === "svg" || tag === "path";
    var node = svg ? document.createElementNS("http://www.w3.org/2000/svg", tag) : document.createElement(tag);
    Object.keys(attrs || {}).forEach(function (name) {
      var value = attrs[name];
      if (value === null || value === undefined || value === false) return;
      if (name === "onclick") node.addEventListener("click", value);
      else node.setAttribute(name, value === true ? "" : value);
    });
    for (var i = 2; i < arguments.length; i++) {
      var child = arguments[i];
      if (child === null || child === undefined || child === false) continue;
      node.appendChild(typeof child === "object" ? child : document.createTextNode(String(child)));
    }
    return node;
  }

  return {
    start: start, call: call, h: h,
    openLink: function (url) { return request("ui/open-link", { url: url }); },
    fullScreen: function () { return request("ui/request-display-mode", { mode: "fullscreen" }); },
    canFullScreen: function () {
      return context.displayMode !== "fullscreen" && (context.availableDisplayModes || []).indexOf("fullscreen") >= 0;
    },
    // What the model should know was done here; it is read with the person's next message.
    tell: function (text) {
      request("ui/update-model-context", { content: [{ type: "text", text: text }] }).catch(function () {});
    }
  };
})();
