"use strict";

const CACHE_NAME = "nexus-shell-v14";
const APP_FILES = [
  "./",
  "./index.html",
  "./NEXUS-standalone.html",
  "./manifest.webmanifest",
  "./nexus-icon.svg",
  "./nexus-icon-192.png",
  "./nexus-icon-512.png",
  "./apple-touch-icon.png",
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(APP_FILES))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((key) => key.startsWith("nexus-shell-") && key !== CACHE_NAME)
          .map((key) => caches.delete(key)),
      ))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  const requestURL = new URL(request.url);
  if (
    request.method !== "GET"
    || requestURL.origin !== self.location.origin
    || requestURL.pathname === "/api"
    || requestURL.pathname.startsWith("/api/")
  ) return;

  event.respondWith(
    fetch(request).then((response) => {
      if (!response.ok) return response;
      return caches.open(CACHE_NAME)
        .then((cache) => cache.put(request, response.clone()))
        .then(() => response);
    }).catch((error) => caches.match(request).then((cached) => {
      if (cached) return cached;
      if (request.mode === "navigate") return caches.match("./NEXUS-standalone.html");
      throw error;
    })),
  );
});
