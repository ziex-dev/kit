pub const State = enum {
    waiting,
    running,
    done,
    failed,
    /// Not run, such as a tool call that was denied.
    skipped,

    pub fn isOver(state: State) bool {
        return state == .done or state == .skipped;
    }

    pub fn verb(state: State) []const u8 {
        return switch (state) {
            .waiting => "Waiting to run",
            .running => "Running",
            .done => "Ran",
            .failed => "Failed to run",
            .skipped => "Didn't run",
        };
    }
};
