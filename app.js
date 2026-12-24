(function () {
    "use strict";

    const QUESTIONS_PER_ROUND = 3;
    const FINAL_QUESTIONS = 5;
    const PREFS_KEY = "famille-en-or:prefs";
    const MAX_HISTORY = 30;
    const INTRO_DURATION = 7000;
    const INTRO_REDUCED_DURATION = 1300;
    const ANNOUNCER_TEXT = "Bienvenue dans La Famille en Or, spécial Noël !";
    const scoreFormat = new Intl.NumberFormat("fr-FR");

    const els = {
        screens: {
            home: document.getElementById("screen-home"),
            game: document.getElementById("screen-game"),
            results: document.getElementById("screen-results")
        },
        teamAInput: document.getElementById("team-a-input"),
        teamBInput: document.getElementById("team-b-input"),
        startBtn: document.getElementById("start-btn"),
        logoBtn: document.getElementById("logo-btn"),
        soundBtn: document.getElementById("sound-btn"),
        restartBtn: document.getElementById("restart-btn"),
        hudRound: document.getElementById("hud-round"),
        board: document.querySelector(".board"),
        qBadge: document.getElementById("q-badge"),
        qText: document.getElementById("q-text"),
        answers: document.getElementById("answers"),
        potValue: document.getElementById("pot-value"),
        potMult: document.getElementById("pot-mult"),
        strikes: document.getElementById("strikes"),
        teamCards: [
            document.getElementById("team-0"),
            document.getElementById("team-1")
        ],
        strikeBtn: document.getElementById("strike-btn"),
        switchBtn: document.getElementById("switch-btn"),
        undoBtn: document.getElementById("undo-btn"),
        revealAllBtn: document.getElementById("reveal-all-btn"),
        nextBtn: document.getElementById("next-btn"),
        proposalInput: document.getElementById("proposal-input"),
        proposalSubmit: document.getElementById("proposal-submit"),
        proposalTurn: document.getElementById("proposal-turn"),
        proposalHint: document.getElementById("proposal-hint"),
        proposals: document.getElementById("proposals"),
        intro: document.getElementById("intro"),
        introTeam: [
            document.getElementById("intro-team-0"),
            document.getElementById("intro-team-1")
        ],
        introSkip: document.getElementById("intro-skip"),
        introSnow: document.getElementById("intro-snow"),
        banner: document.getElementById("banner"),
        resultsKicker: document.getElementById("results-kicker"),
        resultsTitle: document.getElementById("results-title"),
        resultsLede: document.getElementById("results-lede"),
        resultsScores: document.getElementById("results-scores"),
        playAgainBtn: document.getElementById("play-again-btn"),
        resultsHomeBtn: document.getElementById("results-home-btn"),
        confetti: document.getElementById("confetti")
    };

    const state = {
        screen: "home",
        teams: [
            { name: "Famille Martin", score: 0 },
            { name: "Famille Bernard", score: 0 }
        ],
        mode: "round",
        rounds: [],
        roundIndex: 0,
        questionIndex: 0,
        finalQuestions: [],
        finalIndex: 0,
        question: null,
        revealed: [],
        pot: 0,
        strikes: 0,
        activeTeam: 0,
        phase: "play",
        stealTeam: null,
        awarded: null,
        final: { picks: [], tallies: [0, 0] },
        proposals: [],
        hint: null,
        history: [],
        muted: false
    };

    let renderedQuestion = null;
    let bannerTimer = null;
    let audioContext = null;
    let themeGain = null;
    let themeTimer = null;
    let introTimer = null;
    let introHideTimer = null;
    let introVoiceTimer = null;

    function shuffle(list) {
        const items = list.slice();
        for (let i = items.length - 1; i > 0; i -= 1) {
            const j = Math.floor(Math.random() * (i + 1));
            const tmp = items[i];
            items[i] = items[j];
            items[j] = tmp;
        }
        return items;
    }

    function formatScore(value) {
        return scoreFormat.format(value);
    }

    /* ---------- Reconnaissance des propositions ---------- */

    const MATCH_THRESHOLD = 0.78;
    const STOPWORDS = new Set((
        "le la les l un une des du de d au aux a et ou en dans sur sous pour par avec sans " +
        "son sa ses mon ma mes ton ta tes notre nos votre vos leur leurs ce cet cette ces " +
        "il elle ils elles on nous vous je tu se s que qui quoi ne pas plus tres tout tous " +
        "toute toutes comme chez y est sont etre avoir c j qu"
    ).split(" "));

    function normalize(value) {
        return String(value)
            .toLowerCase()
            .replace(/œ/g, "oe")
            .replace(/æ/g, "ae")
            .normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "")
            .replace(/['’`]/g, " ")
            .replace(/[^a-z0-9]+/g, " ")
            .replace(/\s+/g, " ")
            .trim();
    }

    function keywords(normalized) {
        return normalized.split(" ").filter(function (word) {
            return word.length > 1 && !STOPWORDS.has(word);
        });
    }

    function levenshtein(a, b) {
        if (a === b) return 0;
        let previous = [];
        for (let j = 0; j <= b.length; j += 1) previous[j] = j;
        for (let i = 1; i <= a.length; i += 1) {
            const current = [i];
            for (let j = 1; j <= b.length; j += 1) {
                const cost = a.charAt(i - 1) === b.charAt(j - 1) ? 0 : 1;
                current[j] = Math.min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost);
            }
            previous = current;
        }
        return previous[b.length];
    }

    function wordClose(a, b) {
        return 1 - levenshtein(a, b) / Math.max(1, a.length, b.length);
    }

    function similarity(proposal, answer) {
        const left = normalize(proposal);
        const right = normalize(answer);
        if (!left || !right) return 0;
        if (left === right) return 1;

        const leftWords = keywords(left);
        const rightWords = keywords(right);
        if (!leftWords.length || !rightWords.length) {
            return wordClose(left, right);
        }

        const leftSet = new Set(leftWords);
        const rightSet = new Set(rightWords);
        if (leftWords.every(function (word) { return rightSet.has(word); }) ||
            rightWords.every(function (word) { return leftSet.has(word); })) {
            return 1;
        }

        const covered = leftWords.every(function (word) {
            return rightWords.some(function (other) { return wordClose(word, other) >= 0.82; });
        });
        if (covered) return 1;

        const shared = leftWords.filter(function (word) { return rightSet.has(word); }).length;
        const union = new Set(leftWords.concat(rightWords)).size;
        const jaccard = shared / union;
        const close = wordClose(leftWords.join(" "), rightWords.join(" "));
        return Math.max(jaccard, close);
    }

    function answerScore(proposal, answer) {
        let best = similarity(proposal, answer.text);
        (answer.aliases || []).forEach(function (alias) {
            best = Math.max(best, similarity(proposal, alias));
        });
        return best;
    }

    function findAnswer(proposal) {
        if (!state.question) return null;
        let bestIndex = null;
        let bestScore = 0;
        state.question.answers.forEach(function (answer, index) {
            const score = answerScore(proposal, answer);
            if (score >= MATCH_THRESHOLD && score > bestScore) {
                bestScore = score;
                bestIndex = index;
            }
        });
        return bestIndex;
    }

    /* ---------- Audio ---------- */

    function audio() {
        if (state.muted) return null;
        const Ctor = window.AudioContext || window.webkitAudioContext;
        if (!Ctor) return null;
        if (!audioContext) audioContext = new Ctor();
        if (audioContext.state === "suspended") audioContext.resume();
        return audioContext;
    }

    function tone(frequency, start, duration, type, peak, destination) {
        const ctx = audio();
        if (!ctx) return;
        const oscillator = ctx.createOscillator();
        const gain = ctx.createGain();
        oscillator.type = type || "sine";
        oscillator.frequency.value = frequency;
        const at = ctx.currentTime + start;
        gain.gain.setValueAtTime(0.0001, at);
        gain.gain.exponentialRampToValueAtTime(peak || 0.16, at + 0.02);
        gain.gain.exponentialRampToValueAtTime(0.0001, at + duration);
        oscillator.connect(gain);
        gain.connect(destination || ctx.destination);
        oscillator.start(at);
        oscillator.stop(at + duration + 0.03);
    }

    function noise(start, duration, peak, destination) {
        const ctx = audio();
        if (!ctx) return;
        const frames = Math.max(1, Math.floor(ctx.sampleRate * duration));
        const buffer = ctx.createBuffer(1, frames, ctx.sampleRate);
        const data = buffer.getChannelData(0);
        for (let i = 0; i < frames; i += 1) {
            data[i] = (Math.random() * 2 - 1) * (1 - i / frames);
        }
        const source = ctx.createBufferSource();
        const gain = ctx.createGain();
        gain.gain.value = peak;
        source.buffer = buffer;
        source.connect(gain);
        gain.connect(destination || ctx.destination);
        source.start(ctx.currentTime + start);
    }

    function kick(start, destination) {
        tone(150, start, 0.1, "sine", 0.2, destination);
        tone(72, start + 0.02, 0.16, "sine", 0.16, destination);
    }

    function sfx(name) {
        switch (name) {
            case "correct":
                tone(660, 0, 0.14, "triangle", 0.14);
                tone(880, 0.08, 0.16, "triangle", 0.14);
                tone(1320, 0.16, 0.24, "triangle", 0.12);
                break;
            case "wrong":
                tone(150, 0, 0.3, "sawtooth", 0.12);
                tone(96, 0.12, 0.34, "sawtooth", 0.1);
                break;
            case "strike":
                tone(200, 0, 0.18, "square", 0.12);
                tone(150, 0.16, 0.24, "square", 0.12);
                tone(110, 0.34, 0.32, "square", 0.1);
                break;
            case "steal":
                tone(520, 0, 0.1, "triangle", 0.13);
                tone(720, 0.07, 0.1, "triangle", 0.13);
                tone(980, 0.14, 0.26, "triangle", 0.12);
                break;
            case "win":
                [523, 659, 784, 1046].forEach(function (note, index) {
                    tone(note, index * 0.16, 0.3, "triangle", 0.14);
                });
                tone(1318, 0.7, 0.6, "sine", 0.1);
                break;
            default:
                tone(880, 0, 0.05, "triangle", 0.06);
        }
    }

    /* ---------- Générique ---------- */

    function stopTheme() {
        clearTimeout(themeTimer);
        themeTimer = null;
        const node = themeGain;
        themeGain = null;
        if (!node || !audioContext) return;
        try {
            const now = audioContext.currentTime;
            node.gain.cancelScheduledValues(now);
            node.gain.setValueAtTime(Math.max(node.gain.value, 0.0001), now);
            node.gain.exponentialRampToValueAtTime(0.0001, now + 0.12);
            setTimeout(function () {
                node.disconnect();
            }, 260);
        } catch (error) {
            try {
                node.disconnect();
            } catch (ignored) {
                /* déjà déconnecté */
            }
        }
    }

    function chime(frequency, start, duration, peak, destination) {
        tone(frequency, start, duration, "sine", peak, destination);
        tone(frequency * 2.01, start, duration * 0.7, "sine", peak * 0.4, destination);
        tone(frequency * 3.02, start, duration * 0.45, "sine", peak * 0.2, destination);
    }

    function sleighBell(start, destination) {
        noise(start, 0.06, 0.045, destination);
        tone(2350, start, 0.05, "triangle", 0.045, destination);
        tone(3150, start + 0.006, 0.04, "triangle", 0.03, destination);
    }

    function playTheme() {
        const ctx = audio();
        if (!ctx) return;
        stopTheme();

        const master = ctx.createGain();
        master.gain.value = 0.7;
        master.connect(ctx.destination);
        themeGain = master;

        const beat = 0.36;

        for (let pulse = 0; pulse < 17; pulse += 1) {
            sleighBell(pulse * beat, master);
        }
        [0, 1.44, 2.88].forEach(function (start) {
            kick(start, master);
        });

        [
            [659.25, 0, 1],
            [659.25, 1, 1],
            [659.25, 2, 2],
            [659.25, 4, 1],
            [659.25, 5, 1],
            [659.25, 6, 2],
            [659.25, 8, 1],
            [783.99, 9, 1],
            [1046.5, 10, 1],
            [1174.66, 11, 1],
            [1318.51, 12, 3]
        ].forEach(function (note) {
            chime(note[0], note[1] * beat, note[2] * beat - 0.05, 0.11, master);
        });

        [
            [130.81, 0, 2.7],
            [98, 2.88, 1.4],
            [130.81, 4.32, 1.2]
        ].forEach(function (note) {
            tone(note[0], note[1], note[2], "sawtooth", 0.05, master);
        });

        [523.25, 659.25, 783.99, 1046.5, 1318.51].forEach(function (frequency, index) {
            chime(frequency, 5.62 + index * 0.07, 1.5 - index * 0.12, 0.085, master);
        });
        sleighBell(5.62, master);
        sleighBell(5.86, master);
        sleighBell(6.1, master);

        themeTimer = setTimeout(stopTheme, 8000);
    }

    /* ---------- Intro du générique ---------- */

    function isIntroVisible() {
        return Boolean(els.intro) && !els.intro.hidden;
    }

    function announce() {
        if (state.muted) return;
        const synth = window.speechSynthesis;
        const Utterance = window.SpeechSynthesisUtterance;
        if (!synth || typeof Utterance !== "function") return;
        try {
            synth.cancel();
            const voice = new Utterance(ANNOUNCER_TEXT);
            voice.lang = "fr-FR";
            voice.rate = 0.95;
            voice.pitch = 0.85;
            voice.volume = 0.9;
            synth.speak(voice);
        } catch (error) {
            /* synthèse vocale indisponible : l'intro reste visuelle */
        }
    }

    function cancelAnnouncer() {
        clearTimeout(introVoiceTimer);
        introVoiceTimer = null;
        const synth = window.speechSynthesis;
        if (!synth || typeof synth.cancel !== "function") return;
        try {
            synth.cancel();
        } catch (error) {
            /* rien à annuler */
        }
    }

    function prefersReducedMotion() {
        return typeof window.matchMedia === "function" &&
            window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    }

    function seedSnow() {
        if (!els.introSnow || prefersReducedMotion()) return;
        if (els.introSnow.dataset.ready === "1") return;
        els.introSnow.dataset.ready = "1";

        for (let index = 0; index < 60; index += 1) {
            const flake = document.createElement("span");
            flake.className = "intro-flake";
            flake.style.left = (Math.random() * 100).toFixed(2) + "%";
            flake.style.setProperty("--flake-size", (2 + Math.random() * 4).toFixed(2) + "px");
            flake.style.setProperty("--flake-drift", (Math.random() * 26 - 13).toFixed(2) + "vw");
            flake.style.setProperty("--flake-duration", (5 + Math.random() * 6).toFixed(2) + "s");
            flake.style.setProperty("--flake-delay", (-Math.random() * 9).toFixed(2) + "s");
            els.introSnow.appendChild(flake);
        }
    }

    function runIntro() {
        if (!els.intro) return;
        clearTimeout(introTimer);
        clearTimeout(introHideTimer);
        clearTimeout(introVoiceTimer);

        seedSnow();
        els.introTeam[0].textContent = state.teams[0].name;
        els.introTeam[1].textContent = state.teams[1].name;
        els.intro.hidden = false;
        els.intro.classList.remove("is-leaving");

        introVoiceTimer = setTimeout(announce, 1400);
        introTimer = setTimeout(function () {
            endIntro(false);
        }, prefersReducedMotion() ? INTRO_REDUCED_DURATION : INTRO_DURATION);

        if (els.introSkip) els.introSkip.focus();
    }

    function hideIntroNow() {
        clearTimeout(introTimer);
        clearTimeout(introHideTimer);
        introTimer = null;
        introHideTimer = null;
        cancelAnnouncer();
        if (!isIntroVisible()) return;
        els.intro.hidden = true;
        els.intro.classList.remove("is-leaving");
    }

    function endIntro(skipped) {
        if (!isIntroVisible()) return;
        if (els.intro.classList.contains("is-leaving")) return;
        clearTimeout(introTimer);
        introTimer = null;
        cancelAnnouncer();
        if (skipped) stopTheme();

        els.intro.classList.add("is-leaving");
        introHideTimer = setTimeout(function () {
            els.intro.hidden = true;
            els.intro.classList.remove("is-leaving");
            focusProposal();
        }, 520);

        banner(state.teams[0].name + " commence la manche 1 !");
        focusProposal();
    }

    /* ---------- Préférences ---------- */

    function loadPrefs() {
        try {
            const prefs = JSON.parse(localStorage.getItem(PREFS_KEY) || "{}");
            if (typeof prefs.teamA === "string" && prefs.teamA.trim()) els.teamAInput.value = prefs.teamA;
            if (typeof prefs.teamB === "string" && prefs.teamB.trim()) els.teamBInput.value = prefs.teamB;
            state.muted = prefs.muted === true;
        } catch (error) {
            state.muted = false;
        }
        renderSound();
    }

    function savePrefs() {
        try {
            localStorage.setItem(PREFS_KEY, JSON.stringify({
                teamA: els.teamAInput.value.trim(),
                teamB: els.teamBInput.value.trim(),
                muted: state.muted
            }));
        } catch (error) {
            /* stockage indisponible : la partie reste jouable */
        }
    }

    function renderSound() {
        els.soundBtn.textContent = state.muted ? "🔇" : "🔊";
        els.soundBtn.classList.toggle("is-off", state.muted);
        els.soundBtn.setAttribute("aria-pressed", String(!state.muted));
        els.soundBtn.title = state.muted ? "Activer le son" : "Couper le son";
    }

    /* ---------- Navigation ---------- */

    function showScreen(name) {
        state.screen = name;
        Object.keys(els.screens).forEach(function (key) {
            els.screens[key].classList.toggle("is-active", key === name);
        });
        if (name !== "results") clearConfetti();
        window.scrollTo({ top: 0, behavior: "smooth" });
    }

    function banner(message, tone) {
        clearTimeout(bannerTimer);
        els.banner.textContent = message;
        els.banner.classList.toggle("is-danger", tone === "danger");
        els.banner.classList.add("is-visible");
        bannerTimer = setTimeout(function () {
            els.banner.classList.remove("is-visible");
        }, 3600);
    }

    /* ---------- Cycle de jeu ---------- */

    function buildRounds() {
        return window.QUESTION_BANK.rounds.map(function (round) {
            return {
                multiplier: round.multiplier,
                questions: shuffle(round.questions).slice(0, QUESTIONS_PER_ROUND)
            };
        });
    }

    function startGame() {
        const nameA = els.teamAInput.value.trim() || "Famille 1";
        const nameB = els.teamBInput.value.trim() || "Famille 2";
        els.teamAInput.value = nameA;
        els.teamBInput.value = nameB;
        savePrefs();

        state.teams = [
            { name: nameA, score: 0 },
            { name: nameB, score: 0 }
        ];
        state.rounds = buildRounds();
        state.finalQuestions = shuffle(window.QUESTION_BANK.final).slice(0, FINAL_QUESTIONS);
        state.roundIndex = 0;
        state.questionIndex = 0;
        state.mode = "round";
        state.finalIndex = 0;
        state.final = { picks: [], tallies: [0, 0] };
        state.awarded = null;
        state.history = [];
        renderedQuestion = null;

        showScreen("game");
        playTheme();
        loadQuestion();
        runIntro();
    }

    function loadQuestion() {
        const round = state.rounds[state.roundIndex];
        state.question = round.questions[state.questionIndex];
        state.revealed = state.question.answers.map(function () {
            return false;
        });
        state.pot = 0;
        state.strikes = 0;
        state.stealTeam = null;
        state.awarded = null;
        state.history = [];
        state.activeTeam = (state.roundIndex * QUESTIONS_PER_ROUND + state.questionIndex) % 2;
        state.phase = "play";
        state.proposals = [];
        state.hint = null;
        renderedQuestion = null;
        render();
        focusProposal();
    }

    function startFinal() {
        state.mode = "final";
        state.finalIndex = 0;
        state.final = { picks: [], tallies: [0, 0] };
        state.history = [];
        loadFinalQuestion();
        banner("Face à face final : réponses identiques, points doublés !");
    }

    function loadFinalQuestion() {
        state.question = state.finalQuestions[state.finalIndex];
        state.revealed = state.question.answers.map(function () {
            return false;
        });
        state.pot = 0;
        state.strikes = 0;
        state.stealTeam = null;
        state.awarded = null;
        state.history = [];
        state.phase = "pick";
        state.final.picks = [];
        state.proposals = [];
        state.hint = null;
        renderedQuestion = null;
        render();
        focusProposal();
    }

    function multiplier() {
        return state.rounds[state.roundIndex] ? state.rounds[state.roundIndex].multiplier : 1;
    }

    function pushHistory() {
        state.history.push(JSON.stringify({
            teams: state.teams,
            mode: state.mode,
            roundIndex: state.roundIndex,
            questionIndex: state.questionIndex,
            finalIndex: state.finalIndex,
            question: state.question,
            revealed: state.revealed,
            pot: state.pot,
            strikes: state.strikes,
            activeTeam: state.activeTeam,
            phase: state.phase,
            stealTeam: state.stealTeam,
            awarded: state.awarded,
            final: state.final,
            proposals: state.proposals,
            hint: state.hint
        }));
        if (state.history.length > MAX_HISTORY) state.history.shift();
    }

    function undo() {
        const previous = state.history.pop();
        if (!previous) return;
        Object.assign(state, JSON.parse(previous));
        els.banner.classList.remove("is-visible");
        sfx("tick");
        render();
        focusProposal();
    }

    function revealAnswer(index) {
        if (!state.question) return;
        const answers = state.question.answers;
        if (!(index >= 0 && index < answers.length)) return;

        if (state.mode === "final") {
            pickFinalAnswer(index);
            return;
        }
        if (state.phase === "awarded" || state.revealed[index]) return;

        pushHistory();
        applyReveal(index);
    }

    function applyReveal(index) {
        const answers = state.question.answers;
        state.revealed[index] = true;
        state.pot += answers[index].points;
        sfx("correct");

        if (state.phase === "steal") {
            award(state.activeTeam, "steal");
        } else if (state.revealed.every(Boolean)) {
            award(state.activeTeam, "complete");
        }
        render();
    }

    function addStrike() {
        if (state.mode === "final" || state.phase === "awarded") return;
        pushHistory();
        applyStrike();
    }

    function applyStrike() {
        if (state.phase === "steal") {
            const defender = 1 - state.stealTeam;
            sfx("wrong");
            award(defender, "steal-failed");
            render();
            return;
        }

        state.strikes = Math.min(3, state.strikes + 1);
        sfx(state.strikes >= 3 ? "strike" : "wrong");

        if (state.strikes >= 3) {
            state.stealTeam = 1 - state.activeTeam;
            state.activeTeam = state.stealTeam;
            state.phase = "steal";
            banner(state.teams[state.stealTeam].name + " peut voler la banque : une seule réponse !", "danger");
        }
        render();
    }

    function switchTeam() {
        if (state.mode === "final" || state.phase !== "play") return;
        pushHistory();
        state.activeTeam = 1 - state.activeTeam;
        state.hint = null;
        sfx("tick");
        banner(state.teams[state.activeTeam].name + " prend le tableau.");
        render();
        focusProposal();
    }

    function canPropose() {
        if (!state.question || isIntroVisible()) return false;
        if (state.mode === "final") return state.phase === "pick" && state.final.picks.length < 2;
        return state.phase !== "awarded";
    }

    function focusProposal() {
        if (state.screen !== "game" || isIntroVisible()) return;
        if (!els.proposalInput || els.proposalInput.disabled) return;
        try {
            els.proposalInput.focus({ preventScroll: true });
        } catch (error) {
            els.proposalInput.focus();
        }
    }

    function submitProposal() {
        if (!canPropose()) return;

        const raw = els.proposalInput.value.replace(/\s+/g, " ").trim();
        if (!raw) return;
        els.proposalInput.value = "";

        const repeated = state.proposals.some(function (entry) {
            return entry.kind === "bad" && normalize(entry.text) === normalize(raw);
        });
        if (repeated) {
            state.hint = { text: "« " + raw + " » a déjà été proposée.", kind: "dup" };
            sfx("tick");
            render();
            focusProposal();
            return;
        }

        const index = findAnswer(raw);

        if (state.mode === "final") {
            const team = state.teams[state.final.picks.length];
            const last = state.final.picks.length === 1;
            pushHistory();
            state.proposals.push({
                text: "Réponse de " + team.name + (index === null ? " (hors tableau)" : ""),
                kind: index === null ? "bad" : "ok"
            });
            state.hint = last
                ? { text: "Question terminée : comparez les réponses.", kind: "dup" }
                : { text: "Réponse enregistrée pour " + team.name + ". On garde le secret !", kind: "dup" };
            applyFinalPick(index);
            focusProposal();
            return;
        }

        const answers = state.question.answers;
        pushHistory();
        if (index === null) {
            state.proposals.push({ text: raw, kind: "bad" });
            state.hint = { text: "« " + raw + " » n'est pas sur le tableau : erreur.", kind: "bad" };
            applyStrike();
        } else if (state.revealed[index]) {
            state.proposals.push({ text: raw, kind: "dup" });
            state.hint = { text: "« " + answers[index].text + " » a déjà été trouvée.", kind: "dup" };
            sfx("tick");
            render();
        } else {
            state.proposals.push({ text: raw, kind: "ok" });
            state.hint = { text: "Bonne réponse : " + answers[index].text + " (+" + answers[index].points + ")", kind: "ok" };
            applyReveal(index);
        }
        focusProposal();
    }

    function revealAll() {
        if (!state.question || state.mode === "final" || state.phase === "awarded") return;
        pushHistory();
        state.revealed = state.revealed.map(function () {
            return true;
        });
        state.pot = state.question.answers.reduce(function (total, answer) {
            return total + answer.points;
        }, 0);
        award(state.activeTeam, "reveal-all");
        render();
    }

    function award(teamIndex, reason) {
        const points = state.mode === "final" ? state.pot : state.pot * multiplier();
        state.teams[teamIndex].score += points;
        state.phase = "awarded";
        state.awarded = { team: teamIndex, points: points, reason: reason };

        const name = state.teams[teamIndex].name;
        if (points === 0) {
            banner("Aucune réponse trouvée : la banque reste vide.", "danger");
            return;
        }
        if (reason === "steal") {
            banner("Vol réussi par " + name + " : +" + formatScore(points) + " points !");
        } else if (reason === "steal-failed") {
            banner("Vol raté ! " + name + " garde la banque : +" + formatScore(points) + " points.");
        } else if (reason === "complete") {
            banner("Banque remplie ! " + name + " empoche " + formatScore(points) + " points.");
        } else {
            banner(name + " remporte la banque : +" + formatScore(points) + " points.");
        }
        sfx(reason === "steal-failed" ? "wrong" : "steal");
    }

    function nextStep() {
        if (state.phase !== "awarded") return;

        if (state.mode === "final") {
            if (state.finalIndex + 1 < state.finalQuestions.length) {
                state.finalIndex += 1;
                loadFinalQuestion();
            } else {
                finishGame();
            }
            return;
        }

        const round = state.rounds[state.roundIndex];
        if (state.questionIndex + 1 < round.questions.length) {
            state.questionIndex += 1;
            loadQuestion();
            return;
        }
        if (state.roundIndex + 1 < state.rounds.length) {
            state.roundIndex += 1;
            state.questionIndex = 0;
            loadQuestion();
            banner("Manche " + (state.roundIndex + 1) + " : les points comptent ×" +
                state.rounds[state.roundIndex].multiplier + " !");
            return;
        }
        startFinal();
    }

    /* ---------- Face à face final ---------- */

    function pickFinalAnswer(index) {
        if (state.phase !== "pick" || state.final.picks.length >= 2) return;
        pushHistory();
        applyFinalPick(index);
    }

    function applyFinalPick(index) {
        state.final.picks.push(index);
        sfx("tick");
        if (state.final.picks.length === 2) resolveFinalQuestion();
        render();
    }

    function resolveFinalQuestion() {
        const picks = state.final.picks;
        const answers = state.question.answers;
        const pointsA = picks[0] === null ? 0 : answers[picks[0]].points;
        const pointsB = picks[1] === null ? 0 : answers[picks[1]].points;
        const match = picks[0] !== null && picks[0] === picks[1];
        const gainA = match ? pointsA * 2 : pointsA;
        const gainB = match ? pointsB * 2 : pointsB;

        state.final.tallies[0] += gainA;
        state.final.tallies[1] += gainB;
        if (picks[0] !== null) state.revealed[picks[0]] = true;
        if (picks[1] !== null) state.revealed[picks[1]] = true;
        state.phase = "awarded";
        state.awarded = { team: null, points: 0, match: match };

        if (match) {
            banner("Réponses identiques : " + formatScore(gainA) + " et " + formatScore(gainB) + " points doublés !");
            sfx("steal");
        } else if (picks[0] === null || picks[1] === null) {
            banner("Réponse hors tableau : " + formatScore(gainA) + " point" +
                (gainA > 1 ? "s" : "") + " contre " + formatScore(gainB) + " point" + (gainB > 1 ? "s" : "") + ".");
            sfx("wrong");
        } else {
            banner("Réponses différentes : " + formatScore(gainA) + " points contre " + formatScore(gainB) + ".");
            sfx("correct");
        }
    }

    /* ---------- Fin de partie ---------- */

    function finishGame() {
        state.teams[0].score += state.final.tallies[0];
        state.teams[1].score += state.final.tallies[1];
        const scoreA = state.teams[0].score;
        const scoreB = state.teams[1].score;
        const winner = scoreA === scoreB ? null : scoreA > scoreB ? 0 : 1;

        els.resultsKicker.textContent = "Fin de la partie";
        els.resultsTitle.textContent = winner === null ? "Match nul !" : state.teams[winner].name + " l'emporte !";
        els.resultsLede.textContent = winner === null
            ? "Les deux familles terminent à égalité : la banque n'a pas voulu choisir."
            : "Face à face final : " + state.final.tallies[0] + " points contre " + state.final.tallies[1] + ".";

        els.resultsScores.textContent = "";
        state.teams.forEach(function (team, index) {
            const card = document.createElement("div");
            card.className = "score-card" + (winner === index ? " is-winner" : "");

            const tag = document.createElement("p");
            tag.textContent = "Équipe " + (index + 1);

            const name = document.createElement("h3");
            name.textContent = team.name;

            const score = document.createElement("b");
            score.textContent = formatScore(team.score) + " pts";

            card.append(tag, name, score);

            if (winner === index) {
                const crown = document.createElement("span");
                crown.className = "crown";
                crown.textContent = "🏆 Famille en or";
                card.append(crown);
            }
            els.resultsScores.append(card);
        });

        showScreen("results");
        sfx("win");
        launchConfetti();
    }

    function launchConfetti() {
        const colors = ["#f5c34b", "#ffe29a", "#4f8bff", "#ff5f86", "#3ddc97"];
        clearConfetti();
        for (let i = 0; i < 90; i += 1) {
            const piece = document.createElement("span");
            piece.style.left = Math.random() * 100 + "%";
            piece.style.background = colors[i % colors.length];
            piece.style.animationDelay = (Math.random() * 2.6).toFixed(2) + "s";
            piece.style.animationDuration = (2.8 + Math.random() * 2.4).toFixed(2) + "s";
            piece.style.width = 6 + Math.round(Math.random() * 7) + "px";
            piece.style.height = 10 + Math.round(Math.random() * 8) + "px";
            els.confetti.append(piece);
        }
        setTimeout(clearConfetti, 9000);
    }

    function clearConfetti() {
        els.confetti.textContent = "";
    }

    function goHome() {
        const inGame = state.screen === "game";
        if (inGame && !window.confirm("Quitter la partie en cours ?")) return;
        hideIntroNow();
        stopTheme();
        state.mode = "round";
        state.question = null;
        state.history = [];
        renderedQuestion = null;
        showScreen("home");
    }

    /* ---------- Rendu ---------- */

    function render() {
        if (state.screen === "home") return;
        renderHud();
        renderTeams();
        renderBoard();
        renderProposal();
        renderControls();
    }

    function renderProposal() {
        if (!state.question) return;

        const isFinal = state.mode === "final";
        let label = "";
        let placeholder = "Saisissez la réponse…";
        let disabled = false;

        if (isFinal) {
            if (state.phase === "pick") {
                const team = state.teams[state.final.picks.length];
                label = "Au tour de " + team.name;
                placeholder = "Réponse de " + team.name + "…";
            } else {
                label = "Question terminée";
                placeholder = "Réponses enregistrées";
                disabled = true;
            }
        } else if (state.phase === "awarded") {
            label = "Banque attribuée";
            placeholder = "Question terminée";
            disabled = true;
        } else if (state.phase === "steal") {
            label = "Vol : " + state.teams[state.stealTeam].name + " — une seule réponse";
        } else {
            label = "À vous, " + state.teams[state.activeTeam].name;
        }

        els.proposalTurn.textContent = label;
        els.proposalInput.placeholder = placeholder;
        els.proposalInput.disabled = disabled;
        els.proposalSubmit.disabled = disabled;

        const hint = state.hint;
        els.proposalHint.textContent = hint ? hint.text : "Tapez la réponse, puis validez.";
        els.proposalHint.classList.toggle("is-ok", Boolean(hint) && hint.kind === "ok");
        els.proposalHint.classList.toggle("is-bad", Boolean(hint) && hint.kind === "bad");
        els.proposalHint.classList.toggle("is-dup", Boolean(hint) && hint.kind === "dup");

        els.proposals.textContent = "";
        state.proposals.forEach(function (entry) {
            const item = document.createElement("li");
            item.className = "proposal-chip is-" + entry.kind;

            const icon = document.createElement("b");
            icon.textContent = entry.kind === "ok" ? "✓" : entry.kind === "bad" ? "✗" : "↺";
            icon.setAttribute("aria-hidden", "true");

            const value = document.createElement("span");
            value.textContent = entry.text;

            item.append(icon, value);
            els.proposals.append(item);
        });
    }

    function renderHud() {
        if (state.mode === "final") {
            els.hudRound.innerHTML = "Face à face · <b>" + (state.finalIndex + 1) + "/" + state.finalQuestions.length + "</b>";
        } else {
            els.hudRound.innerHTML = "Manche " + (state.roundIndex + 1) + " · <b>×" + multiplier() + "</b>";
        }
    }

    function turnLabel(index) {
        if (state.mode === "final") {
            if (state.phase === "pick") {
                if (state.final.picks.length === 0) return index === 0 ? "À toi de répondre" : "En attente";
                if (state.final.picks.length === 1) return index === 1 ? "À toi de répondre" : "A répondu";
            }
            return "—";
        }
        if (state.phase === "awarded") {
            return state.awarded && state.awarded.team === index ? "Banque gagnée" : "—";
        }
        if (state.phase === "steal") {
            return index === state.stealTeam ? "Vol !" : "Banque en jeu";
        }
        return index === state.activeTeam ? "Au tableau" : "En attente";
    }

    function renderTeams() {
        state.teams.forEach(function (team, index) {
            const card = els.teamCards[index];
            card.querySelector("[data-name]").textContent = team.name;
            card.querySelector("[data-score]").textContent = formatScore(team.score);

            const turn = card.querySelector("[data-turn]");
            turn.textContent = turnLabel(index);
            turn.classList.toggle("is-steal", state.phase === "steal" && index === state.stealTeam);

            const bank = card.querySelector("[data-bank]");
            const won = state.awarded && state.awarded.team === index ? state.awarded.points : 0;
            if (state.mode === "final") {
                bank.textContent = "";
            } else {
                bank.textContent = won ? "+" + formatScore(won) : "";
                bank.classList.remove("is-negative");
            }

            const isActive = state.mode === "final"
                ? state.phase === "pick" && (state.final.picks.length === index)
                : index === state.activeTeam && state.phase !== "awarded";
            card.classList.toggle("is-active", Boolean(isActive));
        });
    }

    function maskAnswer(text) {
        const length = Math.min(14, Math.max(6, text.length));
        return "•".repeat(length);
    }

    function buildAnswerRows(answers) {
        els.answers.textContent = "";
        answers.forEach(function (answer, index) {
            const item = document.createElement("li");
            item.className = "answer";

            const button = document.createElement("button");
            button.type = "button";
            button.className = "answer-btn";
            button.dataset.index = String(index);

            const rank = document.createElement("span");
            rank.className = "answer-rank";
            rank.textContent = String(index + 1);

            const text = document.createElement("span");
            text.className = "answer-text";

            const points = document.createElement("span");
            points.className = "answer-points";

            button.append(rank, text, points);
            item.append(button);
            els.answers.append(item);
        });
    }

    function renderAnswers() {
        const answers = state.question.answers;
        if (renderedQuestion !== state.question) {
            buildAnswerRows(answers);
            renderedQuestion = state.question;
        }

        const rows = els.answers.children;
        const isFinal = state.mode === "final";

        answers.forEach(function (answer, index) {
            const row = rows[index];
            if (!row) return;
            const revealed = Boolean(state.revealed[index]);
            row.classList.toggle("is-revealed", revealed);

            const text = row.querySelector(".answer-text");
            text.textContent = revealed ? answer.text : maskAnswer(answer.text);

            const points = row.querySelector(".answer-points");
            points.textContent = revealed ? String(answer.points) : "–";

            const pickedA = isFinal && state.final.picks[0] === index;
            const pickedB = isFinal && state.final.picks[1] === index;
            row.classList.toggle("is-picked-a", pickedA && !revealed);
            row.classList.toggle("is-picked-b", pickedB && !revealed);
            row.classList.toggle("is-dimmed", isFinal && state.phase === "awarded" && !revealed);

            const button = row.querySelector(".answer-btn");
            const locked = isFinal
                ? state.phase !== "pick" || state.final.picks.length >= 2
                : revealed || state.phase === "awarded";
            button.disabled = locked;
        });
    }

    function renderBoard() {
        if (!state.question) return;

        const isFinal = state.mode === "final";
        els.board.classList.toggle("is-final", isFinal);

        els.qBadge.textContent = isFinal
            ? "Face à face · question " + (state.finalIndex + 1) + "/" + state.finalQuestions.length
            : "Question " + (state.questionIndex + 1) + " · Manche " + (state.roundIndex + 1);
        els.qText.textContent = state.question.text;

        els.potValue.textContent = formatScore(state.pot);
        els.potMult.textContent = isFinal ? "" : "×" + multiplier();

        Array.prototype.forEach.call(els.strikes.children, function (slot, index) {
            slot.classList.toggle("is-lit", index < state.strikes);
        });

        const tallyNames = document.querySelectorAll("[data-final-name]");
        tallyNames.forEach(function (node, index) {
            node.textContent = state.teams[index].name;
        });
        document.querySelector("[data-final-0]").textContent = formatScore(state.final.tallies[0]);
        document.querySelector("[data-final-1]").textContent = formatScore(state.final.tallies[1]);

        renderAnswers();
    }

    function nextLabel() {
        if (state.mode === "final") {
            return state.finalIndex + 1 < state.finalQuestions.length ? "Question suivante" : "Voir les résultats";
        }
        const round = state.rounds[state.roundIndex];
        if (state.questionIndex + 1 < round.questions.length) return "Question suivante";
        if (state.roundIndex + 1 < state.rounds.length) return "Manche " + (state.roundIndex + 2);
        return "Face à face final";
    }

    function renderControls() {
        const isFinal = state.mode === "final";
        const settled = state.phase === "awarded";

        els.strikeBtn.hidden = isFinal;
        els.switchBtn.hidden = isFinal;
        els.revealAllBtn.hidden = isFinal;

        els.strikeBtn.disabled = isFinal || settled;
        els.switchBtn.disabled = isFinal || state.phase !== "play";
        els.revealAllBtn.disabled = isFinal || settled;
        els.undoBtn.disabled = state.history.length === 0;
        els.nextBtn.disabled = !settled;

        els.strikeBtn.innerHTML = (state.phase === "steal" ? "Vol raté" : "Erreur") + " <kbd>X</kbd>";
        els.nextBtn.innerHTML = nextLabel() + " <kbd>⏎</kbd>";
    }

    /* ---------- Événements ---------- */

    els.startBtn.addEventListener("click", startGame);

    [els.teamAInput, els.teamBInput].forEach(function (input) {
        input.addEventListener("keydown", function (event) {
            if (event.key === "Enter") {
                event.preventDefault();
                startGame();
            }
        });
    });

    els.introSkip.addEventListener("click", function () {
        endIntro(true);
    });

    els.intro.addEventListener("click", function (event) {
        if (event.target === els.intro) endIntro(true);
    });

    els.answers.addEventListener("click", function (event) {
        if (isIntroVisible()) return;
        const button = event.target.closest(".answer-btn");
        if (!button) return;
        revealAnswer(Number(button.dataset.index));
    });

    els.proposalSubmit.addEventListener("click", function () {
        submitProposal();
    });

    els.proposalInput.addEventListener("keydown", function (event) {
        if (event.key === "Enter") {
            event.preventDefault();
            submitProposal();
        } else if (event.key === "Escape") {
            els.proposalInput.value = "";
        }
    });

    els.strikeBtn.addEventListener("click", function () {
        if (!isIntroVisible()) addStrike();
    });
    els.switchBtn.addEventListener("click", function () {
        if (!isIntroVisible()) switchTeam();
    });
    els.undoBtn.addEventListener("click", function () {
        if (!isIntroVisible()) undo();
    });
    els.revealAllBtn.addEventListener("click", function () {
        if (!isIntroVisible()) revealAll();
    });
    els.nextBtn.addEventListener("click", function () {
        if (!isIntroVisible()) nextStep();
    });

    els.soundBtn.addEventListener("click", function () {
        state.muted = !state.muted;
        if (state.muted) stopTheme();
        renderSound();
        savePrefs();
        if (!state.muted) sfx("correct");
    });

    els.logoBtn.addEventListener("click", goHome);
    els.restartBtn.addEventListener("click", function () {
        if (state.screen === "home") {
            startGame();
            return;
        }
        if (window.confirm("Nouvelle partie ? La partie en cours sera perdue.")) startGame();
    });

    els.playAgainBtn.addEventListener("click", startGame);
    els.resultsHomeBtn.addEventListener("click", goHome);

    document.addEventListener("keydown", function (event) {
        if (state.screen !== "game") return;

        if (isIntroVisible()) {
            if (event.key === "Escape" || event.key === "Enter" || event.key === " ") {
                event.preventDefault();
                endIntro(true);
            }
            return;
        }

        if (event.ctrlKey || event.metaKey || event.altKey) return;
        if (event.target instanceof HTMLInputElement || event.target instanceof HTMLTextAreaElement) return;

        const key = event.key.toLowerCase();
        if (/^[1-9]$/.test(key)) {
            const index = Number(key) - 1;
            if (state.question && index < state.question.answers.length) {
                event.preventDefault();
                revealAnswer(index);
            }
            return;
        }
        if (key === "x") {
            event.preventDefault();
            addStrike();
            return;
        }
        if (key === "enter" || key === " ") {
            if (!els.nextBtn.disabled) {
                event.preventDefault();
                nextStep();
            }
        }
    });

    loadPrefs();
    renderSound();
    els.screens.home.classList.add("is-active");
})();
