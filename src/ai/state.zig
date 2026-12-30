// How far a step of an agent has got.
pub const State = enum {
    waiting,
    running,
    done,
    failed,
    // Not run, such as a tool call that was denied.
    skipped,

    pub fn isOver(state: State) bool {
        return state == .done or state == .skipped;
    }
};
