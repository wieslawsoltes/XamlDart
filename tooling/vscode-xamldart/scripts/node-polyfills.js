try {
  const streamWeb = require('stream/web');
  global.ReadableStream = global.ReadableStream || streamWeb.ReadableStream;
  global.WritableStream = global.WritableStream || streamWeb.WritableStream;
  global.TransformStream = global.TransformStream || streamWeb.TransformStream;
} catch (error) {
  console.warn('stream/web polyfill failed:', error);
}

try {
  const { Blob } = require('buffer');
  if (Blob && !global.Blob) {
    global.Blob = Blob;
  }
} catch (error) {
  console.warn('buffer polyfill failed:', error);
}

if (typeof global.File === 'undefined' && typeof global.Blob !== 'undefined') {
  global.File = class File extends global.Blob {
    constructor(parts, name, options = {}) {
      super(parts, options);
      this.name = name;
      this.lastModified = options.lastModified || Date.now();
      this.type = options.type || '';
    }
  };
}

try {
  const DOMException = require('domexception');
  if (!global.DOMException) {
    global.DOMException = DOMException;
  }
} catch (error) {
  console.warn('DOMException polyfill failed:', error);
}
