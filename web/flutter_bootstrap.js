{{flutter_js}}
{{flutter_build_config}}

// CanvasKit z własnego serwera (działa offline i bez dostępu do gstatic.com).
_flutter.loader.load({
  config: { canvasKitBaseUrl: 'canvaskit/' },
});
