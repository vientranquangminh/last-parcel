"use strict";

const android = window.LastParcelAndroid;
window.lastParcel = {
  attach(scene, progress, camera) {
    this.setScene = scene;
    this.setProgress = progress;
    this.setCamera = camera;
    android?.ready();
  },
  toggle(id) {
    android?.toggle(id);
  },
};

const canvas = document.getElementById("map");
canvas.addEventListener("webglcontextlost", () => android?.failed(), {once: true});
const engine = new Engine({
  canvas,
  executable: "godot",
  mainPack: "map.pck",
  canvasResizePolicy: 2,
  focusCanvas: false,
  ensureCrossOriginIsolationHeaders: false,
});
engine.startGame().catch(error => {
  console.error(error);
  android?.failed();
});
