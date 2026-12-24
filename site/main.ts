import { Ziex } from "../zig-out/bindings/platforms/cloudflare";
import module from "../zig-out/bin/kit_site.wasm";

export default new Ziex({ module });
