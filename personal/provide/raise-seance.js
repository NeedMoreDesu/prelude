var list = workspace.windowList();
var done = "window-not-found";
for (var i = 0; i < list.length; i++) {
  var w = list[i];
  var cls = ((w.resourceClass || "") + " " + (w.resourceName || "") + " " + (w.caption || "")).toLowerCase();
  if (cls.indexOf("seance") !== -1) {
    workspace.activeWindow = w;
    done = "raised";
    break;
  }
}
print("SEANCERAISE:" + done);
