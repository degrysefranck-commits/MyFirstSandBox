(function () {
    "use strict";

    var burger = document.getElementById("burger");
    var nav = document.getElementById("nav");
    var topbar = document.getElementById("topbar");
    var year = document.getElementById("year");

    if (year) {
        year.textContent = String(new Date().getFullYear());
    }

    function closeNav() {
        if (!nav || !burger) return;
        nav.classList.remove("is-open");
        burger.setAttribute("aria-expanded", "false");
        burger.setAttribute("aria-label", "Ouvrir le menu");
    }

    if (burger && nav) {
        burger.addEventListener("click", function () {
            var open = burger.getAttribute("aria-expanded") === "true";
            if (open) {
                closeNav();
            } else {
                nav.classList.add("is-open");
                burger.setAttribute("aria-expanded", "true");
                burger.setAttribute("aria-label", "Fermer le menu");
            }
        });

        nav.addEventListener("click", function (event) {
            if (event.target.closest("a")) closeNav();
        });

        document.addEventListener("keydown", function (event) {
            if (event.key === "Escape") closeNav();
        });

        window.addEventListener("resize", function () {
            if (window.innerWidth > 880) closeNav();
        });
    }

    if (topbar) {
        var onScroll = function () {
            topbar.classList.toggle("is-stuck", window.scrollY > 8);
        };
        onScroll();
        window.addEventListener("scroll", onScroll, { passive: true });
    }

    var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    var targets = document.querySelectorAll(".card, .steps li, .zone-card, .facts, .contact-card, .contact-aside, .palette-card");

    if (reduceMotion || !("IntersectionObserver" in window)) {
        targets.forEach(function (el) {
            el.classList.add("reveal", "is-visible");
        });
        return;
    }

    var observer = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
            if (!entry.isIntersecting) return;
            entry.target.classList.add("is-visible");
            observer.unobserve(entry.target);
        });
    }, { rootMargin: "0px 0px -12% 0px", threshold: 0.08 });

    targets.forEach(function (el, index) {
        el.classList.add("reveal");
        el.style.transitionDelay = Math.min(index % 3, 2) * 70 + "ms";
        observer.observe(el);
    });
})();
