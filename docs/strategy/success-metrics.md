# How will we know Dstar helped?

[Roadmap](../../ROADMAP.md) · [Publishing plan](content-strategy.md)

The strongest signal is a developer outside this project using a pattern in
their own application and explaining it to somebody else. A busy music room
shows that the instrument is fun, not that a developer adopted Dstar.

## Review at each release

Start with a baseline before changing the entry points. Record the observation
window, numerator and denominator where applicable, and a public link or
anonymised note. Mark missing data as unknown, not zero.

| Question | Evidence to collect | Decision it informs |
| --- | --- | --- |
| Can people find the code? | Number of first-time participants who find an example and its handler within five minutes, out of all who tried | Fix navigation before adding more examples. |
| Can they adapt it? | Ask someone to change a filter and run its test without help. Record the first step that required help. | Improve setup or the recipe at that step. |
| Does the cookbook work? | Recipes with working demo, source, trace and passing test divided by published recipes | Repair incomplete recipes before expanding the list. |
| Can others check our claims? | Independent benchmark reruns with environment, revision and raw output | Explain discrepancies or narrow the claim. |
| Is anyone building with it? | Distinct external applications, contributed examples and independent tutorials, counted separately | Choose the next guide from actual use cases. |
| Can people collaborate reliably? | Successful two-device edits and reconnects out of attempted trials, plus time to convergence under a named workload | Fix reliability issues before inviting a larger audience. |

Count an application once, excluding these demos, forks without changes and
dependency downloads. Ask before naming a private project or quoting feedback.
Use voluntary reports and aggregate observations; no cross-site identity
tracking is needed. Stars, visits and downloads can explain reach, not reuse.

## Release note template

- Release, revision and observation window:
- What someone tried and how we checked it:
- Observed result, sample size and limitations:
- Public evidence or anonymised feedback:
- One change to make next and how to check it:
