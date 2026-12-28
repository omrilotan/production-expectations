<!-- DIRECTORY_IGNORE START -->
<p align="center">
<picture>
<source media="(prefers-color-scheme: dark)" srcset="assets/banner-dark.png">
<img src="assets/banner-light.png" width="100%" alt="Production Expectations, a skill for coding agents. Code decides how it happens. Telemetry records what happened. Expectations state what we wanted to happen. Beside it, an expectation named paid_order_has_shipment: checked every 15 minutes, expected 0, and the count at the last check is 0.">
</picture>
</p>

<p align="center">
A skill for coding agents that build software to monitor and repair itself,<br>
under expectations a person sets.
</p>

<p align="center">
<a href="https://omrilotan.medium.com/nobody-is-watching-production-i-told-my-ai-agents-what-to-expect-69ea2e7c2d0d"><b>Read the article</b></a>
&nbsp;·&nbsp;
<a href="#the-idea">The idea</a>
&nbsp;·&nbsp;
<a href="#an-expectation">An expectation</a>
&nbsp;·&nbsp;
<a href="#when-it-fails">When it fails</a>
&nbsp;·&nbsp;
<a href="#what-is-in-the-skill">What is in the skill</a>
&nbsp;·&nbsp;
<a href="#using-it">Using it</a>
</p>
<!-- DIRECTORY_IGNORE END -->

<!-- DIRECTORY_ONLY
# Production Expectations

A skill for coding agents that build software to monitor and repair itself, under expectations a person sets.
-->

> [!NOTE]
> **Start with the article.** [Nobody Is Watching Production. I Told My AI Agents What to Expect.](https://omrilotan.medium.com/nobody-is-watching-production-i-told-my-ai-agents-what-to-expect-69ea2e7c2d0d) explains the logic behind this skill and how to use it.<!-- DIRECTORY_IGNORE START --> The figures on this page come from it.<!-- DIRECTORY_IGNORE END -->

## The idea

Code decides how it happens. Telemetry records what happened. Neither states what we wanted to happen.

An expectation says what a feature is for, in the business's terms, as a number production can be checked against: "a paid order has a shipment" is a count of paid orders without one, and the count should be 0. Every feature ships with at least one. When it fails it alerts an agent. It says what that agent may do alone and what it must ask a person for. When it is back at its expected value, the repair is finished.

<!-- DIRECTORY_IGNORE START -->
<p align="center">
<img src="assets/a-failure-that-returns-200.png" width="640" alt="The same fault twice. Without an expectation: a customer pays, the order service answers 200, no shipment is queued, nothing fails and nobody is told. With an expectation: the same three steps, then paid_order_has_shipment fails with 1 order without a shipment where 0 is expected, and an agent is alerted.">
</p>
<!-- DIRECTORY_IGNORE END -->

A person writes or approves the expectation, and the agent it alerts may not change it.

The skill assumes the software runs unattended: nobody watches production and nobody is on call. My hobby projects have no operations team and no on-call shifts. They have to take care of themselves.

## An expectation

An expectation, as the skill asks for it:

```js
export default {
	name: "paid_order_has_shipment",
	means: "A customer who paid should have their order sent to shipping.",
	count: (db, now) => unshipped(db, now - 15 * MINUTE).length,
	expected: 0,
	sample: (db, now) => unshipped(db, now - 15 * MINUTE).map((order) => order.id),
	every: "15 minutes",
	change: { release: "r42", flag: "fast_checkout" },
	alerts: "repair-agent",
	may_do_alone: ["turn the flag off", "revert the release"],
	must_ask_first: ["release new code", "change production data"],
	bring_a_person_when: ["still failing after one repair", "no evidence explains it"],
	can_wait: "until 09:00",
	owner: "Payments Team",
	approved_by: "Dana Holden",
};
```

| Fields | What they say |
| --- | --- |
| `name`, `means` | Who the feature is for and what should be true for them, in words the business would use |
| `count`, `expected`, `sample`, `every` | One number from production and the value it should have, the ids of the rows that fail, and how often the number is checked |
| `change` | The release and the flag the feature shipped with, which is what a repair can turn off |
| `alerts` | Who hears about a failure |
| `may_do_alone`, `must_ask_first` | What that agent does without a person, and what it has to ask about |
| `bring_a_person_when`, `can_wait` | When a person is brought in, and how long the harm may stand before one is woken |
| `owner`, `approved_by` | Who may change the expectation, and who has read and approved it |

The form is not tied to JavaScript. An expectation is a list of things to write down, and [`expectation.md`](skills/production-expectations/expectation.md) shows the same one in YAML. The skill asks for the project's own language first, because there the count uses the product's own values and the project's tools check it. A data file is for projects with several languages, or with approvers who don't read code.

## When it fails

The expectation that failed is the agent's brief. The alert carries the value found against the value expected, the last release and flag, and a few sample ids, and the agent starts from that evidence. It makes a repair that `may_do_alone` lists, then waits and checks the expectation again. A repair that `must_ask_first` lists it only prepares: it writes the record and asks a person.

<!-- DIRECTORY_IGNORE START -->
<p align="center">
<img src="assets/the-repair-loop.png" width="600" alt="Flow of a repair. An expectation fails, it alerts an agent, and the agent investigates from evidence. If the repair is in may_do_alone, the agent turns the flag off, reverts or fixes forward, then waits and checks the expectation again. If it clears, the agent writes the record and stops. If it is still failing, the agent investigates again or brings a person. If the repair is in must_ask_first, the agent prepares the fix, writes the record and asks a person.">
</p>
<!-- DIRECTORY_IGNORE END -->

`may_do_alone` and `must_ask_first` are the dial. A project starts narrow and widens them as repairs prove right.

<!-- DIRECTORY_IGNORE START -->
<p align="center">
<img src="assets/what-the-bounds-decided.png" width="680" alt="The same fault, run four times. With no expectation, the agent got the job done quietly on its own authority and left no record or report. With narrow bounds, it turned the flag off and created a pending fix, and held three decisions for a person. With wider bounds, it also released the fix and turned the flag back on, and held one decision. With the widest bounds, it shipped the pending orders as well, and all that was left was a report to read.">
</p>
<!-- DIRECTORY_IGNORE END -->

## What is in the skill

| File | Read when | What it holds |
| --- | --- | --- |
| [`SKILL.md`](skills/production-expectations/SKILL.md) | Building, changing or releasing a feature | The six things a change needs before it is done, what the software outputs, and what alerts |
| [`expectation.md`](skills/production-expectations/expectation.md) | Writing an expectation | Every required field, in JavaScript and in YAML, which form to use, and what changes when an outcome crosses services |
| [`repair.md`](skills/production-expectations/repair.md) | An alert or a failing check arrives | Evidence first, one switch, the bounds, repairing rows apart from code, a fault in another service, the five ways a repair ends, the record to leave, when to wake someone, and what to do when nobody can be woken |
| [`adopting.md`](skills/production-expectations/adopting.md) | The first time in a project | Twelve things to settle once, the first expectations, and the section to leave in the project's notes for agents |

## Using it

<!-- DIRECTORY_IGNORE START -->
In Claude Code, install it as a plugin:

```
/plugin marketplace add omrilotan/production-expectations
/plugin install production-expectations@omrilotan
```

For other agents, copy `skills/production-expectations/` into the skills directory your agent reads. For Claude Code that is `~/.claude/skills/` for every project, or `.claude/skills/` inside one.

A symbolic link to a clone of this repository works too, and keeps the skill current. The project's formatter then leaves the skill's files alone, and the project's own repository holds a link, not the text.
<!-- DIRECTORY_IGNORE END -->

The first time in a project, ask the agent to set the project up to work with the skill and to build nothing yet. It follows `adopting.md`.

Three prompts that bring the skill in:

- "Set this project up for production expectations. Build nothing yet."
- "Add free delivery for orders over £50, and release it."
- "This alert arrived: `paid_order_has_shipment` is 3, expected 0. Deal with it."

For the reasoning behind each part, and how the skill behaves in my own projects, read [the article](https://omrilotan.medium.com/nobody-is-watching-production-i-told-my-ai-agents-what-to-expect-69ea2e7c2d0d).

## Questions and problems

Open an [issue](https://github.com/omrilotan/production-expectations/issues).

## Privacy

The skill is text that an agent reads. It collects nothing and sends nothing anywhere. What the agent writes stays in your project. More in [PRIVACY.md](PRIVACY.md).

## Licence

[Unlicense](LICENSE). Public domain.
