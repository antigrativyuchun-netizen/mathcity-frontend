(function () {
  var today = new Date();
  var newYearSeason =
    (today.getMonth() === 11 && today.getDate() >= 1) ||
    (today.getMonth() === 0 && today.getDate() <= 15);

  function applyBranding() {
    document.querySelectorAll('[data-seasonal-brand-icon]').forEach(function (icon) {
      icon.href = newYearSeason ? icon.dataset.newyear : icon.dataset.legacy;
    });
    document.querySelectorAll('[data-seasonal-brand-meta]').forEach(function (meta) {
      meta.content = newYearSeason ? meta.dataset.newyear : meta.dataset.legacy;
    });
    document.querySelectorAll('[data-seasonal-brand-source]').forEach(function (source) {
      source.srcset = newYearSeason
        ? source.dataset.newyearSrcset
        : source.dataset.legacySrcset;
    });
    var manifest = document.querySelector('[data-seasonal-brand-manifest]');
    if (manifest) {
      manifest.href = newYearSeason ? manifest.dataset.newyear : manifest.dataset.legacy;
    }

    document.querySelectorAll('[data-seasonal-brand-image]').forEach(function (image) {
      image.src = newYearSeason ? image.dataset.newyear : image.dataset.legacy;
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', applyBranding, { once: true });
  } else {
    applyBranding();
  }
})();
