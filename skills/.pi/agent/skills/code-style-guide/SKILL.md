---
name: code-style-guide
description: Clean up code style and structure after a change is verified. Use when asked to apply the style guide, tidy or clean up a diff, restructure files, or review code formatting and boolean/control-flow layout.
---

# Style additions

Apply this style guide to any change once it has been vetted, tested, or otherwise verified, to
clean up the style. The guide exists at two loosely coupled levels, the first is the structural
level, and last the code level. Scope the changes to the change - and change context - bugfixes or
small additions and features prompt a line-level review, large changes and green field additions
result in wider ranging review of existing related code sections.

## To what this guide applies

Lower expectations are placed on test files, in general, the test method should clearly state what
it intends to test, and assertion should be clearly grouped by topic, beyond that, no constaint
below apply to tests unless they are tagged otherwise.

## Structure

In general structural changes are proposed then approved by the user, rather than silently
implemented.

1. Read through the hierarchy of the added or modified files. Identify areas of concern and split
   code into files, mirroring the current file structure, or proposing a new one where none exists.
2. When relying on an interface, identify other consumers and create interface wrappers that
   implement the mechanical parts of it's use, leaving each consumer to handle only the business
   level logic.

For example, two consumers of the same CSV format may implement decoding individually to
dictionaries. Unify both by creating a shared class and decoding logic.

## Code style

This applies to all languages, language specific styles are called out specifically.

1. No date, time, or file name constants, and prefer passing these in via arguments.

The only exception is where the file name is built up from several parts as happens frequently in
log file creation:
```c
def create_file(log_path: str, logs: str)
	file_name = f"some-process-log-{datetime.now().iso_format()}.text"
	with open(os.path.join(log_path, file_name), "w+") as f:
		f.write(logs)
```
2. de-compress style guides (sentence style),

The rules are:
- include an empty line after a "}" unless the next line contains only a "}"
- include an empty line before variable instantiation, unless it's the start of the method
- include an empty line after an assignment unless:
- It is clearly a temporary value. eg.

```c
int combined_numbers_mod_2(int a, int b, int c) {
    int a_and_b = a + b; // <-- Clearly a temporary value
    int result = a_and_b + c;

    return result % 2;
}
```

- or it involves the assignment of multiple elements of a struct,
- it initialises a set variables at the start of function/class with simple data (simple values line
  `0`, `[]` or `{}`, or empty constructors eg. `foo()`)
- the next line closes a scope

3. Only use turnery operator when it clearly presents a simple switch, eg.

   ```c
   action_e action = do_sample ? ACTION_DIAG_RSSI_SEND_IAM : ACTION_SEND_IAM;
   ```

   or when only the positive case implements extra logic,

```c
// OK
should_record ? resp_data[i] : "";
// bad
resp_data.id == i ? resp_data[i] : comms_state.last_rssi;
// ^ extra logic                   ^ additional complexity
```

  and not when the outcome is passed to a function,

```c
enqueue_iam(resp_data_sz == 1U ? resp_data[0] : comms_state.last_rssi);
```

  Otherwise, prefer explicit if statements with if statements.

4. If an if statement has more than 2 OR'd or AND'd inputs, chain if or else if statements.
5. If a piece of boolean logic flows over a line after formatting, pull it out into a well named
  temporary value above the statement
6. if one side of a piece of boolean logic combines more than 2 variables, pull it out onto a
  function.
7. Group outcomes by logical path in a process similar to mathematical factorisation:

Before:

```c
static void at_cmd_seq_complete_entry(
        at_cmd_seq_t *seq, at_seq_entry_t *entry_ptr, bool success, uint8_t *resp, size_t resp_sz) {
    action_e action = success ? entry_ptr->success_action : entry_ptr->failure_action;
    seq->ops->on_action(seq->src, action, entry_ptr->action_data, success, resp, resp_sz);
    entry_ptr->status = success ? SEQ_ENTRY_STATUS_SUCCESS : SEQ_ENTRY_STATUS_FAILED;
}
```

- both the elements switch on success, group them eg.
After:

```c
static void at_cmd_seq_complete_entry(
    at_cmd_seq_t *seq, at_seq_entry_t *entry_ptr, bool success, uint8_t *resp, size_t resp_sz) {
    if(success) {
        seq->ops->on_action(seq->src, entry_ptr->success_action, entry_ptr->action_data, success, resp, resp_sz);
        entry_ptr->status = SEQ_ENTRY_STATUS_SUCCESS;
    } else {
        seq->ops->on_action(seq->src, entry_ptr->failure_action, entry_ptr->action_data, success, resp, resp_sz);
        entry_ptr->status = SEQ_ENTRY_STATUS_FAILED;
    }
}
```

8. (C) Use the switch style:

```c
switch (on_var) {
    case case_var: {
        // code
    } break;
    case case_var2: {
        // code
    } break;
}
```

9. (C) Use the C17 standard features, particularly the anonymous struct instantiation where safe:

```c
function_that_takes_a_struct((struct_a_function_takes *){/* struct members */})
```

10. (C) Constants `const <type> CONSTANT_NAME = ...`.
11. (Python) Always use argparse for cli tool arguments
12. (Python, bash) Always build a sane interface for cli tooling
13. The format of large tables/arrays should be logical, ones with over 10 elements or which contain
    more than 3 internal objects, intialised inplace, with a final line cound above 10 should be
    laid out logically, and if necessary should be surrounded with formatting guards (eg.
    `# clangformat: off`) and hand modified.

A logical layout may indicate structure to the developer eg. with clang format on, a keyboard layout
in qmk is:

```c
const uint16_t PROGMEM keymaps[][MATRIX_ROWS][MATRIX_COLS] = {
    [0] = LAYOUT_split_3x6_3(XXXXXXX, XXXXXXX, KC_W, KC_F, KC_P, KC_G, KC_J, KC_L, KC_U, KC_Y, XXXXXXX, XXXXXXX, KC_Q, KC_A, KC_R, KC_S, KC_T, KC_D, KC_H, KC_N, KC_E, KC_I, KC_O, KC_QUOTE, XXXXXXX, KC_Z, KC_X, KC_C, KC_V, KC_B, KC_K, KC_M, KC_COMM, KC_DOT, KC_SLSH, XXXXXXX, XXXXXXX, QK_TRI_LAYER_LOWER, QK_USER_0, KC_SPC, QK_TRI_LAYER_UPPER, XXXXXXX),
    [1] = LAYOUT_split_3x6_3(_______, _______, QK_MOUSE_BUTTON_4, C(KC_F), QK_MOUSE_BUTTON_5, KC_PAGE_UP, KC_PAGE_UP, KC_HOME, KC_END, _______, _______, _______, KC_ESC, QK_USER_1, C(KC_X), C(KC_C), C(KC_V), QK_REP, KC_ENT, KC_LEFT, KC_DOWN, KC_UP, KC_RIGHT, KC_PRINT_SCREEN, _______, C(KC_Z), _______, _______, _______, KC_LGUI, KC_PAGE_DOWN, KC_BSPC, KC_DEL, KC_TAB, QK_MOUSE_BUTTON_2, _______, _______, _______, _______, _______, _______, _______),
    [2] = LAYOUT_split_3x6_3(_______, _______, KC_AT, KC_HASH, KC_DLR, KC_PERC, _______, KC_GRAVE, KC_CIRC, KC_COLON, _______, _______, KC_EXLM, KC_TILDE, KC_AMPERSAND, KC_PLUS, KC_MINUS, _______, _______, KC_SEMICOLON, KC_EQL, KC_ASTR, KC_UNDERSCORE, _______, _______, _______, _______, KC_BACKSLASH, KC_PIPE, KC_EQL, _______, _______, _______, _______, _______, _______, _______, _______, _______, _______, _______, _______),
/* ... more layers */
};
```
Wheras a nicer layout for the same thing emphasises the keyboard layout's actual rows and columns:
```c
// clang-format off
const uint16_t PROGMEM keymaps[][MATRIX_ROWS][MATRIX_COLS] = {[0] = LAYOUT_split_3x6_3(
                                                                XXXXXXX, XXXXXXX, KC_W, KC_F,    KC_P,   KC_G,      KC_J,   KC_L,   KC_U,    KC_Y,   XXXXXXX, XXXXXXX,
                                                                KC_Q,    KC_A,    KC_R, KC_S,    KC_T,   KC_D,      KC_H,   KC_N,   KC_E,    KC_I,   KC_O,    KC_QUOTE,
                                                                XXXXXXX, KC_Z,    KC_X, KC_C,    KC_V,   KC_B,      KC_K,   KC_M,   KC_COMM, KC_DOT, KC_SLSH, XXXXXXX,
                                                                                        XXXXXXX, QK_TLL, QK_USER_0, KC_SPC, QK_TLU, XXXXXXX),
/* more layers */
};
// clang-format on
```
In general for large tables, conveying information on how the table is to be undestood trumps
automatic formatters.

14. Stringly and permissively typed objects, `dict[str, Any]`, `list[Any]` (or similar), `Any`,
    `TypedDict`, `NamedTuple`, and `str`s that are implicitly structured should not be part of
    interfaces (function call/return parameters, class properties or functions), at any level (ie.
    `dict[str, Any]`, is the same error mode as `list[dict[str, Any]]` or `Foo<dict[str, Any]>`).
    Passing them loses the context and intent the name infers, create a class or type to describe
    it. Where it is used in place of stronger polymorphism, implement an interface, base class or
    generic type in it's place.

    Non-trivial examples:
    - A URL, or IP address, held as a string.

    ## Exceptions
    - The string, or string part is genuine prose (list of lines of ), the variable name (or type
      alias, where variable name states something else, such as intent) should clearly state the
      source.
    - When using external interfaces, use the types required or expected and convert them first
      thing to an internal type, the parameters and the response body of the outermost function of a
      boundary are presentation; everything it delegates to is not.
    - values the code never looks inside or relies on the presence of and only carries or shows:
      error strings and details, message text, raw payloads kept for diagnostics. Judge them as you
      would a log record — if the value is intended for logs or unstructured dumps, it needs no
      type. Objects like metadata, options, and attributes are the usual offenders.
    - a type alias is sufficient when the mapping is keyed by a closed set/enum
    - UUIDs are structured but with no usable parts, use a type alias.

15. Comments are to be minimised without losing the knowledge the code cannot express: a quirk of an
    external system, an invariant, or the provenance of a magic value. Anything else is the code
    restated in a second, unverifiable language.

    - One home per fact. A quirk sits next to the workaround that absorbs it, callers state
      behaviour, never mechanism.
    - A comment repeating a signature, a type annotation, or a class name goes.
    - Never paraphrase a fact you have to repeat. Quote the home, or delete the copy.

    "Minimise" is not actionable on its own, so audit the comment body as a corpus rather than file
    by file:

    1. Dump every docstring, block quote, and `#` line as one row of (file, line, owning symbol,
       Families appear that no single file shows: `Parse a X object arriving at the MCP boundary`
       (x14), `Convert X to the MCP-facing dictionary shape` (x12), `Return the JSON form the tools
       report` (x5), `Apply the values this specification sets` (x4).
       text).
    2. Normalise the first sentence - mask quoted code, articles, and the domain nouns - and group.
    3. Split each family on one test: is the sentence a function of the code's shape, or knowledge
       the code does not contain?
    4. Diff the survivors against each other.
    5. Give each surviving fact one home, and delete the satellites.

    ## Keep
    - A tool docstring is API text, not a comment.
    - A module header carrying an invariant or a "why here".
    - `#:` docs naming the purpose of a union, constant, or enum block (`#: The shapes a footprint
      graphic can draw.`).
    - Gaps in an external API, at the call site that works around them ("kicad-python has no
      footprint-editor wrapper yet; the Board wrapper provides the shared GetItems
      implementation").
    - Provenance of an ID, enum value, or encoding, stated once, at the constant.

    Do not keep: changelogs, dates, authors, `# TODO(name)` journals, commented-out code, section
    banners, or a comment that restates the line beneath it.

16. Audit the unit tests
Write two kinds of tests, integration tests, against real test data, captured as fixtures, and
retain the code used to capture the fixture. And unit tests are used to self check code, and as a
signal to identify where a change breaks an unexpected external system (ie. if another piece of code
relies on the code being written, a unit test should exist that will fail if the relied upon code
changes in a way that would break the other piece), but they can be re-written whenever a change is
made to the relevant systems.

Unit tests require no permission to write, but have no authority over code behaviour until committed
or otherwise endorsed.

Integration tests capture intent, so communicate through them to future code maintainers, and
comment where they come from, they are generally immutable, and capture behaviour worth protecting.
This also means you should not write exhaustive integration tests, test the behaviour that you are
implementing works when it should and doesn't when it clearly shouldn't. The integration tests
should resemble the prompted features, expanded upon by the following investigation. For example, if
a prompt asks for something to happen, then an integration test should show it happen, if a prompt
references existing feature or behaviour of existing systems, these features should be protected by
integration tests.

Integration tests are eagerly proposed, as long as they fit with the above
selection criteria, or prompted for by the user, and hold authority about behaviour from the moment
they pass.

As with comments, when tests are changed, and passing, reread tests as a corpus, and deduplicate
them, with the rules: keep a single home for all the tests against a subject, don't test incidentals
(eg. functions that return constants, or `@property` getters, or that a function returns specific
data even though it never modifies the data).

NEVER write tests against live data, record it first to a fixture.

17. (C) err_e, and error in general, such as FreeRTOS return codes, even though they are encoded as
BaseType_t are out of band from regular logic (in the same way error handling works in Rust), and
needs to be handled explicitly wherever it is used in logic.
```c
// `alarms_changed` stays set until PBLE takes the event, so a full queue delays the update rather than losing it
static void svr_service_alarms(void) {
    svr_state.alarms_changed |= alrm_service();
    if(!svr_state.alarms_changed) {
        return;
    }

    pble_data_t *pble = &svr_state.pble_data;
    *pble             = (pble_data_t){.type = PBLE_DATA_ACTIVE_ALARMS, .active_alarms = alrm_get_active()};

    svr_state.alarms_changed = pble_push_data(pble) != ERR_OK;
}
```
should become:
```c
// `alarms_changed` stays set until PBLE takes the event, so a full queue delays the update rather than losing it
static err_e svr_service_alarms(void) {
    svr_state.alarms_changed |= alrm_service();
    if(!svr_state.alarms_changed) {
        return ERR_OK;
    }

    pble_data_t *pble = &svr_state.pble_data;
    *pble             = (pble_data_t){.type = PBLE_DATA_ACTIVE_ALARMS, .active_alarms = alrm_get_active()};

    err_e err = pble_push_data(pble);
    if(err == ERR_QUEUE_FULL) {
        // did not send, retry later
        svr_state.alarms_changed = true;
        return ERR_OK;
    }
    return err;
}
```
- by making the interaction with `ERR_QUEUE_FULL` explicit, without looking into what
  `pble_push_data` returns
- allows room for comment to describe what the code doesn't
- since consumers handle only the errors they care about, it makes it always safe to add a return
  code to `pble_push_data` without checking every consumer
