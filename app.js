(function () {
    "use strict";

    const QUESTIONS_PER_ROUND = 3;
    const FINAL_QUESTIONS = 5;
    const PREFS_KEY = "famille-en-or:prefs";
    const MAX_HISTORY = 30;
    const scoreFormat = new Intl.NumberFormat("fr-FR");

    const els = {
        screens: {
            home: document.getElementById("screen-home"),
            game: document.getElementById("screen-game"),
            results: document.getElementById("screen-results")
        },
        teamAInput: document.getElementById("team-a-input"),
        teamBInput: document.getElementById("team-b-input"),
        setupForm: document.getElementById("setup-form"),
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
        history: [],
        muted: false
    };

    let renderedQuestion = null;
    let bannerTimer = null;
    let audioContext = null;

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

    /* ---------- Audio ---------- */

    function audio() {
        if (state.muted) return null;
        const Ctor = window.AudioContext || window.webkitAudioContext;
        if (!Ctor) return null;
        if (!audioContext) audioContext = new Ctor();
        if (audioContext.state === "suspended") audioContext.resume();
        return audioContext;
    }

    function tone(frequency, start, duration, type, peak) {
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
        gain.connect(ctx.destination);
        oscillator.start(at);
        oscillator.stop(at + duration + 0.03);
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
        loadQuestion();
        banner(state.teams[0].name + " commence la manche 1 !");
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
        renderedQuestion = null;
        render();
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
        renderedQuestion = null;
        render();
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
            final: state.final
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
        sfx("tick");
        banner(state.teams[state.activeTeam].name + " prend le tableau.");
        render();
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
        state.final.picks.push(index);
        sfx("tick");
        if (state.final.picks.length === 2) resolveFinalQuestion();
        render();
    }

    function resolveFinalQuestion() {
        const picks = state.final.picks;
        const answers = state.question.answers;
        const pointsA = answers[picks[0]].points;
        const pointsB = answers[picks[1]].points;
        const match = picks[0] === picks[1];
        const gainA = match ? pointsA * 2 : pointsA;
        const gainB = match ? pointsB * 2 : pointsB;

        state.final.tallies[0] += gainA;
        state.final.tallies[1] += gainB;
        state.revealed[picks[0]] = true;
        state.revealed[picks[1]] = true;
        state.phase = "awarded";
        state.awarded = { team: null, points: 0, match: match };

        if (match) {
            banner("Réponses identiques : " + formatScore(gainA) + " et " + formatScore(gainB) + " points doublés !");
            sfx("steal");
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
        renderControls();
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

    els.setupForm.addEventListener("submit", function (event) {
        event.preventDefault();
        startGame();
    });

    els.answers.addEventListener("click", function (event) {
        const button = event.target.closest(".answer-btn");
        if (!button) return;
        revealAnswer(Number(button.dataset.index));
    });

    els.strikeBtn.addEventListener("click", addStrike);
    els.switchBtn.addEventListener("click", switchTeam);
    els.undoBtn.addEventListener("click", undo);
    els.revealAllBtn.addEventListener("click", revealAll);
    els.nextBtn.addEventListener("click", nextStep);

    els.soundBtn.addEventListener("click", function () {
        state.muted = !state.muted;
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
