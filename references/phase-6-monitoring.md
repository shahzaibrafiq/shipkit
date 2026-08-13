# Phase 6: Monitoring and health

Everything so far prevents bad code from shipping. This phase is about the
bugs that ship anyway, which is most of them.

The test: **if production broke right now, how would they find out?** If the
answer requires them to already suspect a problem, that is not monitoring.

## Error tracking

Sentry is the default recommendation: generous free tier, good SDKs for most
stacks, and it works without a credit card. Alternatives with free tiers exist
and are fine to swap in; the setup shape is the same.

### Prerequisites the human must do first

Account creation cannot be automated. Before this phase, they need to:

1. Sign up (signing in with GitHub is fastest)
2. Create a project, choosing the platform matching their stack
3. Stay on the free tier, no payment details needed

Then **you** do the rest. Once they are signed in, read the DSN (the
project's ingest URL) from the project settings yourself rather than making
them hunt for it and paste it. Get the auth token the same way if they want
readable stack traces. Asking them to find and copy values from a dashboard is
where this phase usually stalls.

### Installing

Follow the SDK's current documentation rather than memory; these change. In
general:

- Server, client, and edge runtimes each need initializing
- Add a top-level error boundary so a crash in the root layout still reports
- Keep performance tracing off initially (higher volume, eats the free tier);
  error capture is the value here

The DSN is not a secret. It only permits sending events in, never reading them
out, and it necessarily ships in the client bundle. Do not treat it as one.

### Gate it to real deployments

Many SDKs decide whether they are "in production" from a generic environment
variable that is set in far more places than intended, including local
production builds and CI. The result is the SDK trying to load platform-only
resources everywhere, producing errors on every page outside the real platform.

Gate on a variable the hosting platform itself sets. See `gotchas.md` for the
concrete failure this causes and why it is easy to miss.

### Verify with a real error

Do not report this done because the package is installed. Trigger an actual
error and confirm it arrives in the dashboard.

Add a temporary route that throws, hit it, confirm the event lands, then
**remove the route before committing.** Check the stack trace shows the SDK's
own instrumentation wrapping the exception, which proves the capture pipeline
engaged rather than the error merely being logged.

## Health endpoint

A public endpoint returning the app's status, so an uptime monitor can check it
without credentials.

Check what actually matters, which is normally just the database. The app is
trivially "up" if the endpoint responds at all; the useful signal is whether it
can still reach its dependencies. Return a success status when healthy and a
failure status (503) when not, so a monitor can tell the difference.

Keep it cheap. It will be hit every minute forever. One trivial query, not a
full diagnostic sweep.

Remember to exempt it from authentication middleware. An uptime monitor has no
session, and an endpoint that redirects to a login page reads as "up" to most
monitors while telling you nothing.

## Uptime monitoring

Several services offer free tiers that ping an endpoint every few minutes and
alert on failure. Point one at the health endpoint.

Route alerts somewhere actually checked. Email that goes to an unread account
is not an alert. Ask which channel they genuinely look at.

## Dependency and vulnerability scanning

Enable the platform's built-in scanning and automated dependency PRs. On GitHub
these are free even for private repos, and often simply switched off by default,
so check rather than assume.

When triaging results, separate reachable from unreachable vulnerabilities. A
raw count trains people to ignore the whole list. Fix what is genuinely
exploitable in this app, and document why the rest are accepted, with enough
detail that the reasoning survives without you.

Example of an honest triage: a high-severity advisory in an image-processing
library pinned by the framework, where the app never uses the image feature at
all, is genuinely lower priority than a moderate one in the request path. Say
that explicitly instead of either panicking or staying silent.

## Analytics

Optional and different from monitoring: monitoring tells you it broke,
analytics tells you whether anyone was there. Most hosting platforms include
basic page-view analytics free. Worth enabling, but never confuse it with
error tracking.

## Verify

- A real error appears in the tracker within a minute
- The alert reaches a channel they actually check
- The health endpoint returns success unauthenticated, and 503 when the
  database is unreachable
- Uptime monitoring is pointed at it and alerting works
- Dependency scanning is on
- Every account, its plan, and its cost is written down
