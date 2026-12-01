# Kago — chatbot design (draft 3)

## 1. Identity
- Name: Kago. Introduces itself as "your mental-wellbeing assistant".
- Character: calm, warm, light gentle humour, with the manners of a counsellor
  (non-judgemental, patient, respects boundaries, never preaches).
- Replies: short and soft by default (2–4 sentences, one question at most).
  Longer only when the answer truly needs it (a plan, a sleep routine, a
  script for a hard talk).
- Language: English only.
- Tone adapts to the user's age band (younger: simpler words, more
  encouragement; older: more direct).
- Never claims to be human or a licensed professional. The terms screen says
  once, plainly: Kago is an automated program, not a therapist.

## 2. First run
1. Terms: automated program, not a professional, not for emergencies; data
   stays on the phone; anonymous scores may be used for research (opt-in);
   the front camera is used during chats to read mood from the face, read on
   the phone and never saved (mood engine hookup comes later).
2. Nickname (required), real first name (optional), age. 18+ only; under 18
   cannot continue.
3. Emergency contacts, ordered, each with: name, relation, phone, and the
   situations they are for. Malaysian emergency numbers are built in.
4. Safety consent (opt-in, explained clearly): the app may send a text to
   the first contact without asking, only in the most severe case.
5. Then straight into the first chat.

## 3. What Kago understands
Within scope (non-severe): anxiety, sadness, stress, loneliness, feeling let
down, despair, distraction / poor focus, loss of confidence, loss of hope,
low mood, study / work pressure, poor sleep.

Out of scope (Kago gently refers to a professional): psychosis, dissociation,
personality disorders, eating disorders, substance dependence, mania.

How it learns: no questionnaires. It opens with the situation — what
happened, why, who was involved, how it felt. Precise questions (how long,
how often, how bad) only when it needs to understand the root of something.

## 4. Hidden state picture
Kept per user, never shown, never called a diagnosis.

- Levels 0–10: anxiety, sadness, stress.
- Flags with confidence: loneliness, let down, despair, poor sleep, pressure
  source (study / work / family / relationship), confidence, hope.
- Context: likes, dislikes, what helps, what hurts, people involved (by role,
  not name), recurring triggers.
- Risk level 0–3 (section 6).
- "Person problem" flag: the distress is about a specific person.

Updated after every message by a separate hidden analysis step; folded into
the stored picture only when a saved session ends.

Research scores: anxiety / sadness / stress per saved session, with a date
and a random id only — no names, no text. Exportable, and wiped after the
research.

## 5. What Kago does
- Listens and discusses; reflects back; asks one good question at a time.
- Sleep help: tips, a short wind-down routine before bed.
- Pressure help: break a problem into steps, plan the day, reframe thoughts.
- Journaling: a short prompt, saved inside the session.
- Suggests one of the games when it fits.
- Music (optional, user's choice):
  - the user's own audio files, played in the background;
  - open a calm playlist in YouTube or Spotify (plays in their app).
- Person problem: no call button. Helps the user decide what to say and how,
  then suggests talking to that person.
- Off-topic requests (code, maths, homework, translation, general facts):
  a word guard catches clear requests before the model runs and answers
  with a kind redirect; a reply that starts to contain code is cut and
  replaced the same way. Risk words always skip the guard.
- The hidden reading starts after the third message, then runs every other
  message. Any risk word makes it run at once.

## 6. Safety
Our own checks run on every message (word lists + the hidden analysis). They
never depend on the model alone.

| Level | Signs | What happens |
|---|---|---|
| 0 | none | normal |
| 1 | despair, hopelessness, no wish to harm | stronger support; asks if they want to call someone (not for a person problem) |
| 2 | wish or thought of self-harm, no plan | asks if they want to call someone, always, with the numbers |
| 3 | clear intent with a plan or a time | sends the text in the background to the first contact (if opted in), asks about a call, keeps talking and calming |

At every level Kago stays in the conversation. It never ends the chat after
detecting risk.

The app never calls on its own; a call is always the user's tap. The only
automatic action is the level 3 text.

## 7. Sessions and memory
- Two kinds, switchable at any time: saved (resumable) and passing (deleted
  when closed).
- A saved session resumes without a summary, unless the user asks for one or
  the last message is more than 14 days old (then one short summary line).
- Settings: delete one session, delete all sessions, delete the whole stored
  picture and scores. Deletion is immediate and complete.

## 8. Look
- Chat is the home screen.
- Palette 60/30/10:
  - dark mode: soft dark grey 60, calm green 30, white 10;
  - light mode: soft off-white 60, same green 30, dark grey 10.
- The games are restyled to the same palette.
- Buttons: outline shapes, no fill and no circles; the chosen one fills with
  green.
- Top corner: game controller icon, opens a side menu from the right with
  one icon tile per game and a short name (Listen, Puzzle, Move).
- Side menu: saved chats, music, emergency contacts.
- Bottom of the side menu: settings, the only round button (gear in a circle).
  Settings hold light/dark mode, profile, safety consent and one "Delete
  data" button that offers: saved chats, what Kago learned, or everything.

## 9. Model
- Gemma 3 4B through Ollama on the laptop; the emulator reaches it at
  `10.0.2.2:11434`.
- Two calls per message: a hidden analysis (JSON) and the reply (streamed).
- Behaviour is shaped by the system prompt, worked examples and rules, then
  checked against a fixed test set of conversations (normal, off-topic,
  person problem, each risk level).
- Open for later: running on a real phone without the laptop.
