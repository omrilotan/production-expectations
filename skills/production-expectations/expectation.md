# The expectation

Every piece of information below is required. The form is not: an expectation is a list of things to write down, and it ports to any language or data format. Two forms of the same expectation follow. The values are an example: use the project's names.

## In the project's own language (preferred)

JavaScript here. In Python, Go or anything else, write the same fields in that language.

```js
export default {
	name: "paid_order_has_shipment",
	// Who it is for, and what should be true for them, in the business's words. No implementation words.
	means: "A customer who paid should have their order sent to shipping.",
	// One number from production. Here: orders paid more than 15 minutes ago
	// that have no shipment. The 15 minutes is a grace period.
	count: (db, now) => unshipped(db, now - 15 * MINUTE).length,
	expected: 0,
	// Ids of the rows that fail, for the alert's evidence.
	sample: (db, now) => unshipped(db, now - 15 * MINUTE).map((order) => order.id),
	every: "15 minutes",
	// The id the release tool reports, or the one you made. Until you have it, "next".
	change: { release: "r42", flag: "fast_checkout" },
	// An agent, or a person until there is one.
	alerts: "repair-agent",
	may_do_alone: ["turn the flag off", "revert the release"],
	must_ask_first: ["release new code", "change production data"],
	// When the alerted agent stops and hands the failure to a person. `can_wait` says whether that wakes them.
	bring_a_person_when: ["still failing after one repair", "no evidence explains it"],
	// How long what `means` describes may stay untrue before a person is woken, in the owner's local time.
	can_wait: "until 09:00",
	// Who may change this. Never the agent it alerts.
	owner: "Payments Team",
	// The person, or the different agent, who has read it. "none" until one has.
	approved_by: "Dana Holden",
};
```

## In a data file

The same expectation in YAML. The count becomes a query the runner executes, or the path of a command that prints the number.

```yaml
name: paid_order_has_shipment
# Who it is for, and what should be true for them, in the business's words. No implementation words.
means: A customer who paid should have their order sent to shipping.
# One number from production. The 15 minutes is a grace period.
count: |
  SELECT COUNT(*) FROM orders
  WHERE paid_at < :now - INTERVAL '15 minutes' AND shipment_id IS NULL
expected: 0
# Ids of the rows that fail, for the alert's evidence.
sample: |
  SELECT id FROM orders
  WHERE paid_at < :now - INTERVAL '15 minutes' AND shipment_id IS NULL
  LIMIT 20
every: 15 minutes
# The id the release tool reports, or the one you made. Until you have it, "next".
change:
  release: r42
  flag: fast_checkout
# An agent, or a person until there is one.
alerts: repair-agent
may_do_alone:
  - turn the flag off
  - revert the release
must_ask_first:
  - release new code
  - change production data
# When the alerted agent stops and hands the failure to a person. `can_wait` says whether that wakes them.
bring_a_person_when:
  - still failing after one repair
  - no evidence explains it
# How long what `means` describes may stay untrue before a person is woken, in the owner's local time.
can_wait: until 09:00
# Who may change this. Never the agent it alerts.
owner: Payments Team
# The person, or the different agent, who has read it. "none" until one has.
approved_by: Dana Holden
```

## Which form to use

**Use the project's own language when you can.** If the project already has expectations or checks, use their form (see "The project's own form wins" in `SKILL.md`).

- **The count is code.** In the project's language it uses the product's own values: the same grace period, the same retention time, the same query helpers. When the product changes one, the expectation changes with it. A copy of the value in a data file goes stale without anything failing.
- **The project's tools check it.** A type checker or a test catches a missing field or a renamed column before the release. A data file gets that only from a validator you add.
- **It is one file.** Nothing to parse, bundle or load at run time, and no second place that can disagree with the first.

**Use a data file** when the people who approve expectations do not read code, or when something outside the code has to read the bounds and the schedule. Keep every field in the file, validate the file in the project's tests, and choose a format that allows comments: the comments carry the reasons.

A project in several languages does not need a data file for that reason alone. Write each expectation in the language of the runner that runs it.

## More examples

The grace period comes from the promise, not from a default. `every` does not have to match it.

| `name` | `means` | Grace period | `every` |
| --- | --- | --- | --- |
| `signup_has_confirmation_email` | A person who signed up should get a link to confirm their address. | 10 minutes | 5 minutes |
| `paid_order_has_shipment` | A customer who paid should have their order sent to shipping. | 15 minutes | 15 minutes |
| `paid_order_shipped_in_time` | A customer who paid should have their order shipped within two days. | 2 days | 1 hour |

The last one runs every hour so that an order shows within an hour of becoming late. It and `paid_order_has_shipment` watch two outcomes on the same orders, a code fault and a slow warehouse, so they are two expectations.

## Writing one

- **Write `means` first, from the request,** as a sentence with "should", the way a test suite names its tests: who it is for and what should be true for them. When it fails, the sentence reads as what is not happening. For a sign-up: "A person who signed up should get a link to confirm their address." If you cannot say who it is for, you do not yet know what the feature is for.
- **One expectation for each outcome.** Look first for one that already watches it. Two that watch the same outcome alert twice for one failure, and one of them goes out of date. If the existing one needs to change, see "When your change makes an existing expectation wrong".
- **Keep the name of an existing expectation.** The run log, "failing since" and the record are filed under it. A new name starts the history again, so past failures and the values from first runs no longer show beside it. If a name has to change, write the old name in the record.
- **Put a time in `means` only when someone was promised it.** "Within two days" was told to the customer, so it is in the sentence. A grace period that only absorbs system lag stays in the count.
- **Prefer a count that should be 0** over a rate. It works at any traffic, and one failure is visible.
- **Check from data the product already keeps.** Do not add a table, a column or a log of people so that an expectation can count. If it cannot be checked without new stored data, say so and ask.
- **`approved_by` stays "none"** until a person or a different agent has read it. The agent that wrote the code is the wrong one to judge its expectation.

## Decisions that are not yours

`can_wait`, `bring_a_person_when`, the bounds and the owner are the business's to decide. If the request does not give them and nobody can be asked now, write your proposal marked as one (`can_wait: "proposed: until 09:00"`), and list it under open decisions in the record. Do not write a guess as if it were decided, and do not wake someone to ask.

- **Bounds are the project's dial.** Start narrow. The owner widens them as repairs prove right.
- **`can_wait` governs waking only.** The expectation still runs and still fails in the record. If the project's only route to a person wakes them, propose the route and do not wire it.
- **When nobody is on call**, `may_do_alone` is all that happens until the owner next looks. Ask of each expectation whether anything in its `may_do_alone` would help the people `means` names. Turning a new feature off rarely does: it puts back the state the feature was built to end. When nothing would, the failure waits for the owner. List that as an open decision, and propose the wider bound that would help, such as "release a fix that has a failing test" or "run the job again". Do not write the wider bound as decided. `can_wait` then says how long the owner may take to look, not when to wake them.
- **When the worst failure cannot be watched** (a job that deletes the wrong row leaves nothing to count), say so under open decisions. Do not add stored data to make it countable.
- **When every switch causes the failure it guards** (turning off a deletion job breaks the promise to delete), leave the switch out of `may_do_alone`, list what is safe instead, such as running the job again, and say why.

## Rows from before the change

- **Run it against production before the change is switched on**, once its migrations are applied. Rows that already fail are a finding for the record.
- **Scope it to what the change is responsible for.** Start it from the release, using the release time the platform records, so it begins at its expected value and a new failure shows.
- **Scope the code the same way.** New code does not act on rows from before its release unless the request says so. A retry that sweeps up last week's failures sends last week's messages.
- **You do not repair old rows on your own.** That is a change to production data. The exception is a request that asks for exactly that, such as a clean-up job: the request is the yes. Say in the first lines of your report what will be changed or deleted, and when. Its expectation then counts old rows too, after one interval of the job from the release.

## When your change makes an existing expectation wrong

A change that alters what is wanted (preorders ship on the release date, not at once) leaves the old expectation failing for ever. Do not edit it yourself. Draft the new wording, get its owner's yes, and ship the two together. If the owner cannot be asked, do not switch the change on.

## When the outcome crosses services

A paid order is taken by one service and shipped by another. Each has its own releases, its own data and often its own owner.

- **It lives above the services**: at the root, or with the project's shared checks, beside a runner that can reach each service. An expectation for an outcome inside one service lives in that service.
- **Count through what each service offers the others**: its read API, its events. Do not open a service's database from outside it unless the project already does. If nothing can see both sides, say so and ask. Do not add a shared store so that an expectation can count.
- **`change` is a list, one entry for each service the outcome depends on**: `change: [{ service: "orders", release: "o43", flag: "order_paid_queue" }, { service: "shipping", release: "s19", flag: "auto_ship" }]`. Leave `flag` out of an entry when no flag controls the outcome there. At adoption each entry's release is `"adopted <date>"`.
- **One owner: whoever owns the promise in `means`.** That is the team the hurt customer would go to, which may not be the team whose code fails. List the other services' owners in `bring_a_person_when`, each with their service ("the fault is in shipping: Fulfilment Team").
- **Each bound names its service**: "turn orders' flag `order_paid_queue` off", "run shipping's consumer again". A switch, a release or data in a service whose owner has not agreed to that bound goes in `must_ask_first`.

## Scheduled work

A deadline has to be one the runner can see pass. A check that runs once a day, in the same run as the job it watches, cannot fail a deadline one hour after that run: the next run comes after the catch-up. Run the check more often, or set the deadline in terms of runs ("sent by the end of the Monday run").

An outcome expectation with a grace period catches a job that has stopped. Add a record that the job ran, and an expectation on it, only when nothing else would notice. Whether the runner itself is alive has to be checked from outside it.

## The runner

If the project has none: one command that runs every expectation, prints one JSON line each (`at`, `name`, `value`, `expected`, `ok`, `sample`), appends the line to a run log, and exits non-zero when any fails. It runs at the shortest `every`. The run log is what gives an alert its "failing since".

The runner only reports. The project's alert route sends the alert: it takes a failing line, adds `means`, `change` and the bounds from the expectation and "failing since" from the run log, and sends that to whoever `alerts` names. A missed run shows from outside the runner, when the newest line in the run log is older than the shortest `every`.
