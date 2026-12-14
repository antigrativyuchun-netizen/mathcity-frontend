(function () {
  var today = new Date();
  var newYearSeason =
    (today.getMonth() === 11 && today.getDate() >= 1) ||
    (today.getMonth() === 0 && today.getDate() <= 15);

  document.querySelectorAll('[data-admin-seasonal-image]').forEach(function (image) {
    image.src = newYearSeason ? image.dataset.newyear : image.dataset.legacy;
  });
  document.querySelectorAll('[data-admin-seasonal-icon]').forEach(function (icon) {
    icon.href = newYearSeason ? icon.dataset.newyear : icon.dataset.legacy;
  });
})();
