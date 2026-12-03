# Grove versions

Each version is one merge into `main`. Work on other branches waits for that merge, which
makes the next version. Each line is one feature. The newest version is first.

`scripts/github_release.sh` puts the lines of the version on its GitHub release.

## 1.3.0 · 2026-10-27

- **Routine:** turn on the Routine switch in a task's panel and pick "every N days, weeks or months". The task comes back that long after the day you last ticked it. It sits in a new Routines list at the top of the Tasks panel, late ones first, with a bar that fills as time runs out ("3 days left", "Due today", then red "Late 2 days"). A tick marks it done today and it stays in the list; drag it onto a day and tick the block for the same. Each tick pays its reward, the panel shows "Done 6 times, last on 12 Nov", and you get one reminder at 09:00 on the due day.
- **Goal map:** a goal is now a Habit or a Project. A Project has a short description, a by-when date in the Deadlines panel, and a map of squares on the new Goals screen: each square shows what must be done first, and it can wait for a reply with a countdown. Drag a Ready square from the Goals panel onto a day to plan it. A step can have a length: it stays the same as its block, both ways, and a ticked step adds to the time done. A block holds one step. A new step starts loose, with no line.
- **Notebooks:** the Notes screen has a sidebar with All notes, Inbox, Daily, Weekly, Pinned, Meetings, With tasks and Archive, your own notebooks with sections and colours, and your tags. Drag a note to sort it, move it with "Move to notebook…", and archive notes you are done with.
- **Reorganise rest of day:** a button next to "Timeline" on today's planner. Say how much of each open task and goal block you have done with a bar or a number, and Grove plans what is left from now until your sleep line: tasks with a deadline first, then goals, then other tasks. What does not fit goes back to today's list. One ⌘Z undoes it all. On today's timeline it takes the place of "Plan my day", which stays on other days, in the week view and in the day menu.
- **Wake-up and sleep lines from the day menu:** the "+" above the schedule is gone. Right-click a day name (on a phone, press and hold) to add or remove the wake-up and sleep lines of that day. On Today, use the date at the top.
- **Sun and moon icons:** each date in the Planner and on Today has a sun and a moon. Press the sun to pick a wake-up time (07:00 to 09:00). Press the moon to pick a sleep time (22:00 to 24:00). Press again to change or remove it.
- **Buttons you can see:** each task and subtask row has a "…" button with its menu, on a phone too. The circle you tick has a bigger press area. After you delete something, the message at the bottom has an Undo button for 6 seconds. The "…" of a notebook is always in the header of its list.
- **Task or activity, any time:** turn a task block into an activity, or an activity into a task, from the block's menu, the task panel or the activity editor. The block stays where it is, and one ⌘Z undoes it.
- **Notes panel removed from the dock:** the dock at the top left now has Tasks, Goals and Deadlines. Notes live on the Notes screen.
- **Agent folder:** each agent chat has its own folder on the computer that runs the agent. The agent can save files there, like notes or a draft page, and it cannot change files anywhere else. The chat lists the files it saved. Settings ▸ Agent shows the folder and can delete all agent files.
- **Task panel stays on the Planner:** the panel of an open task or goal block now shows only on the Planner and Today screens. Notes, Calendar and the other screens hide it. Go back to the Planner and it is there again.
- **Goals panel in two halves:** the Goals panel in the dock now has Projects on top and Habits below, each half the height, each with its own scroll and its own "+". The "+" opens the form of that type at once. The old "Add a goal…" line is gone.
- **Agent services:** turn on the services of your Claude Code (Gmail, Google Drive, Notion and more) one by one in Settings ▸ Agent. The agent only gets their tools that read, and never runs commands. The "Email" switch of a chat is now "Services".

## 1.2.0 · 2026-10-21

- **Plan tomorrow:** Grove learns when you usually fall asleep from when you stop using your phone and Mac, and reminds you to plan tomorrow before bed. On the Mac, closing the window keeps Grove in the menu bar, and it opens at login.
- **No empty day notes:** Grove no longer makes a note for a day by itself. Press "Start a note" to make one. A day note you leave empty is deleted.
- **Weather low and high:** each day shows its lowest and highest temperature.
- **Activities:** reserve time that is not a task, like lunch or a train ride. Drag a new block in the Planner and press "Activity" under the title. It has soft stripes and no checkbox, and it never counts as done or late.
- **Agents screen:** a new tab shows what each agent does, live, on every device. Chat with the agent, link notes, tasks and files with "+", answer its questions, and press Apply on the plan changes it proposes. Jobs queue and run in the background. You can stop a job at any time.

## 1.1.0 · 2026-10-21

- **Ask the agent:** a computer with the `claude` command reads a task and writes a draft for you. It only reads and drafts. A phone can ask, and the computer does the work.
- **Day menu:** right-click a day name in the Planner or a day in the Calendar (on a phone, press and hold). Add an event, a deadline or a task to that day, or open its daily or weekly note.
- **Weather:** each day in the Planner shows the weather at the top, from your location or a town you pick.
- **Wake-up and sleep lines anywhere:** right-click empty time in any day of the Planner to add the wake-up or sleep line at that time, or to move it there.
- **Scrolling is safe:** a two-finger scroll over the edge of a block no longer makes the block longer or shorter.

## 1.0.0

- **First Grove for macOS, Windows, Android and iOS:** the Flutter app, with sync between your devices.
