# FastAPI Study Guide

A reading plan for getting back up to speed, built around this project's code.
Work through it in order. Each step has something to read, something to look at in
our code, and a check. Don't move on until you can answer the check without looking.

Total: about 3 to 4 hours. Split it over a few sittings.


## How to read

- Read with `backend/app/venues/` open next to the docs.
- Skip anything you don't need yet. This guide tells you what to skip.
- The docs use `async def` in many examples. **We use plain `def`** (step 7 explains why).
- The docs often keep everything in one file. We split it into three (step 5).


## The map: what happens on one request

Keep this in mind while reading. Every step explains one part of it.

```
Browser: GET /venues
   |
   v
main.py          app.include_router(venue_router)     the route exists because of this
   |
   v
venues/router.py @router.get("")                      matches the URL
   |             Depends(get_db)                      opens a session
   |             list_venues(db=db)                   calls the service
   v
venues/service.py  list_venues                        runs the SQL, builds VenueSummary objects
   |
   v
venues/router.py   response_model=list[VenueSummary]  validates and filters the output
   |
   v
FastAPI            converts to JSON and sends it
   |
   v
database.py        get_db finishes, closes the session
```


## Step 1: One route in one file (20 min)

**Read:** [First Steps](https://fastapi.tiangolo.com/tutorial/first-steps/)

Focus on what `app = FastAPI()` is, what `@app.get("/")` does, and what the function's
return value turns into. Also try `/docs`.

**In our code:** `backend/app/main.py`, the `/health` route.

**Check:**
- What does the decorator do to the function underneath it?
- What is the difference between `return {"status": "ok"}` and `return {get_venues}`?
  Why does one work and the other crash?


## Step 2: Getting data out of the URL (30 min)

**Read:**
- [Path Parameters](https://fastapi.tiangolo.com/tutorial/path-params/)
- [Query Parameters](https://fastapi.tiangolo.com/tutorial/query-params/)

Skip the `Enum` and "file paths" sections of Path Parameters for now.

**In our code:** nothing yet. `/venues/{id}/tables` will be our first path parameter.

**Check:**
- In `/venues/5`, how does FastAPI know `5` should be an `int`?
- What does the client get back for `/venues/abc`, and who produces that response?
- How does FastAPI decide whether a function argument is a path or a query parameter?


## Step 3: Schemas and the response (40 min)

**Read:**
- [Python Types Intro](https://fastapi.tiangolo.com/python-types/) (skim it, you know most of this from Java)
- [Request Body](https://fastapi.tiangolo.com/tutorial/body/) (for what `BaseModel` is)
- [Response Model](https://fastapi.tiangolo.com/tutorial/response-model/)

Read Response Model up to the section on filtering data. Skip the rest for now.

**In our code:** `venues/schemas.py`, and `response_model=` in `venues/router.py`.

**Check:**
- What is the difference between `Venue` in `models.py` and `VenueSummary` in `schemas.py`?
  Which one is the database, and which one is the JSON?
- What would change in the response if we removed `response_model=`?
- Why can't you read `free_tables` off a `Venue` object?


## Step 4: Dependencies (40 min)

**Read:**
- [Dependencies](https://fastapi.tiangolo.com/tutorial/dependencies/)
- [Dependencies with yield](https://fastapi.tiangolo.com/tutorial/dependencies/dependencies-with-yield/)

Stop at the end of the first page. The sub-pages on classes as dependencies and
sub-dependencies can wait. On the yield page, skip the advanced exception sections.

**In our code:** `get_db` in `backend/app/database.py`, and `Depends(get_db)` in the router.

**Check:**
- Who calls `get_db`? Do we ever call it ourselves?
- Which lines of `get_db` run before the route function, and which run after?
- What happens around request 16 if `db.close()` is missing? (Our `/venues` log showed the
  session finishing with `ROLLBACK`. Why is that fine?)


## Step 5: Multiple files and APIRouter (30 min)

This is the page behind the router task. Read it slowly.

**Read:** [Bigger Applications](https://fastapi.tiangolo.com/tutorial/bigger-applications/)

Their project is laid out differently: they have one `routers/` folder, and we have one
folder per feature. The idea is the same. Skip the sections on `dependencies=[...]`,
router-level `responses`, and nested routers.

**In our code:** `venues/router.py`, and the two new lines in `main.py`.

**Our rule for the three files:**

| File | Knows about | Must not contain |
|---|---|---|
| `router.py` | URLs, status codes, `Depends` | SQL |
| `service.py` | SQL, business logic | HTTP, status codes* |
| `schemas.py` | The JSON shape | Logic, queries |

\* Step 6 revisits this for errors.

**Check:**
- Why did `/venues` return 404 before `include_router` was added?
- With `prefix="/venues"`, what full URL does `@router.get("/{id}/tables")` serve?
- Why do we import it as `router as venue_router` in `main.py`?


## Step 6: Errors (15 min)

**Read:** [Handling Errors](https://fastapi.tiangolo.com/tutorial/handling-errors/)

Read the `HTTPException` part only.

**In our code:** nothing yet. `/venues/{id}/tables` will need a 404 for an unknown venue.

**Check:**
- What should the client get when venue 999 doesn't exist?
- Our service is not supposed to know about HTTP. So where should `HTTPException` be raised?
  Bring your answer to the next session and we'll decide it together.


## Step 7: `def` vs `async def` (20 min)

**Read:** [Concurrency and async / await](https://fastapi.tiangolo.com/async/)

Read "In a hurry?" and the "Very Technical Details" section. The burger story in the
middle is optional.

**In our code:** every route is plain `def`, because our database driver is sync.

**Check:**
- What exactly goes wrong if a blocking database call runs inside `async def`?
- Why wouldn't you notice it when testing alone?
- Does `async def` mean "live data"? (It doesn't. Say what it does mean.)


## Step 8: Build one from a blank file (45 min)

Reading won't make this stick. This step will.

Create a practice branch, so none of this has to be kept:

```powershell
git switch -c practice/fastapi-drill
```

Without copying from `venues/router.py`, add **`GET /venues/{venue_id}`**, which returns one
`VenueSummary`, or a 404 if the venue doesn't exist or isn't active.

Checklist, in the order a request travels:

1. [ ] Service function in `service.py`, taking `db` and `venue_id`
2. [ ] Route in `router.py`, with a path parameter and `response_model`
3. [ ] Plain `def`
4. [ ] `Depends(get_db)`
5. [ ] The route calls the service function, using `()`
6. [ ] 404 for an unknown venue
7. [ ] Test `/venues/1`, `/venues/4`, `/venues/999` and `/venues/abc`

You don't need `main.py` this time. Think about why.

When finished, ask Claude to review it. Then go back to main and delete the branch:

```powershell
git switch main
git branch -D practice/fastapi-drill
```


## Mistakes from the router task

Check for these every time you write a route:

| Mistake | What went wrong | Remember |
|---|---|---|
| `return {get_venues}` | Returned a set holding the function | `name` is the function, `name()` calls it, `{}` builds a set or dict |
| `async def` | Blocking DB call on the event loop | Sync driver means plain `def` |
| No `response_model` | No enforced JSON contract | Set it on every route that returns data |
| Router not mounted | 404, the route never existed | New router means `include_router` in `main.py` |
| `from app.models import Venue` in the router | Unused auto-import | Routers don't touch models |


## When you're done

Come back to the single-query rewrite of `list_venues`, on `feature/venues-single-query`,
starting with the two open questions:

1. Why `LEFT JOIN` rather than `JOIN`? Think about what would happen to Buddies.
2. How do you get the free count and the total count in the same row?
