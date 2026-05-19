let Uploaders = {};

Uploaders.S3 = function (entries, onViewError) {
  entries.forEach((entry) => {
    let xhr = new XMLHttpRequest();
    let uploadFailed = false;

    onViewError(() => xhr.abort());

    xhr.upload.addEventListener("progress", (event) => {
      if (!event.lengthComputable) return;

      let percent = Math.round((event.loaded / event.total) * 100);
      if (percent < 100) entry.progress(percent);
    });

    xhr.onerror = () => {
      if (uploadFailed) return;
      uploadFailed = true;
      entry.error("Upload failed");
    };

    xhr.onabort = () => {
      if (uploadFailed) return;
      uploadFailed = true;
      entry.error("Upload canceled");
    };

    xhr.onload = () => {
      if (xhr.status >= 200 && xhr.status < 300) {
        entry.progress(100);
      } else {
        entry.error(`Upload failed with status ${xhr.status}`);
      }
    };

    xhr.open(entry.meta.method || "PUT", entry.meta.url, true);

    Object.entries(entry.meta.headers || {}).forEach(([key, value]) => {
      xhr.setRequestHeader(key, value);
    });

    xhr.send(entry.file);
  });
};

export default Uploaders;
