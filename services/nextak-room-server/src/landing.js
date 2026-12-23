// 邀請內容只在 # 之後，於本機交給 App，不會送出。
(function () {
  var $ = function (id) { return document.getElementById(id); };
  var zh = /^zh/i.test(navigator.language || "");
  var secret = location.hash.slice(1);
  var valid = /^[A-Za-z0-9_-]{43}\.[A-Za-z0-9_-]{43}$/.test(secret);
  if (!zh) {
    document.documentElement.lang = "en";
    $("title").textContent = "Join a NexTAK session";
    $("text").textContent = "Tap “Open app” on your phone to join. No account needed.";
    $("open").textContent = "Open app";
    $("get").textContent = "Get the app";
  }
  if (!valid) {
    $("text").textContent = zh
      ? "這個連結不完整，請向開場的人重新索取。"
      : "This link is incomplete. Ask the host for a new one.";
    return;
  }
  var path = "join?s=" + encodeURIComponent(location.origin) + "&k=" + secret;
  $("open").href = /Android/i.test(navigator.userAgent)
    ? "intent://" + path + "#Intent;scheme=nextak;package=app.nextak.nextak;end"
    : "nextak://" + path;
  $("open").hidden = false;
})();
