// Native mesh/capture helpers shared by the rover and fixed-arm environments.
import "model.flex";
import "../../build/flex/sim/dependencies.flex";

global ps_device = 0;
global ps_material = 0;
global ps_mesh = 0;
global ps_cube = 0;
global ps_ball_mesh = 0;
global ps_tyre_mesh = 0;
global ps_gpu_model = 0;
global ps_draw_model = 0;
global ps_tint = 0;

fn ps_require(ok) {
    if !ok { pl_print(2, "PuppyBot simulation renderer: "); if gui_error { pl_print(2, gui_error); } pl_print(2, "\n"); syscall(231, 1, 0, 0, 0, 0, 0); } return ok;
}

fn ps_vertex(p, x, y, z, nx, ny, nz, r, g, b) {
    gui__put32(p, pb_f64_to_f32(x)); gui__put32(p + 4, pb_f64_to_f32(y)); gui__put32(p + 8, pb_f64_to_f32(z));
    gui__put32(p + 12, pb_f64_to_f32(nx)); gui__put32(p + 16, pb_f64_to_f32(ny)); gui__put32(p + 20, pb_f64_to_f32(nz));
    gui__put32(p + 24, r); gui__put32(p + 28, g); gui__put32(p + 32, b); return 0;
}

fn ps_new_mesh(data, count) {
    let attributes = alloc(144); pb_zero(attributes, 144); let i = 0;
    while i < 3 { let a = attributes + i * 48; store64(a, i); store64(a + 8, 3); store64(a + 16, 0x1406); store64(a + 32, i * 12); i = i + 1; }
    let mesh = render_mesh(ps_device, 36, attributes, 3); syscall(11, attributes, 144, 0, 0, 0, 0); ps_require(mesh);
    ps_require(render_mesh_upload(mesh, data, count, 0x88e4)); return mesh;
}

fn ps_shapes() {
    let data = alloc(36 * 36); let face = 0;
    while face < 6 {
        let axis = face / 2; let sign = 1; if face % 2 { sign = -1; } let i = 0;
        while i < 6 {
            let corner = i; if i == 3 { corner = 0; } if i == 4 { corner = 2; } if i == 5 { corner = 3; }
            let u = -1; let v = -1; if corner == 1 || corner == 2 { u = 1; } if corner >= 2 { v = 1; }
            let p = data + (face * 6 + i) * 36; let k = 0;
            while k < 3 { let position = 0; let normal = 0;
                if k == axis { position = sign; normal = sign; } else if k == (axis + 1) % 3 { position = u * sign; } else { position = v; }
                render_float(p + k * 4, position, 1); render_float(p + 12 + k * 4, normal, 1); render_float(p + 24 + k * 4, 1, 1); k = k + 1;
            }
            i = i + 1;
        }
        face = face + 1;
    }
    ps_cube = ps_new_mesh(data, 36); syscall(11, data, 36 * 36, 0, 0, 0, 0);
    data = alloc(24 * 12 * 6 * 36); let at = 0; let lat = 0;
    while lat < 12 {
        let lon = 0;
        while lon < 24 {
            let i = 0;
            while i < 6 {
                let a = lon; let b = lat;
                if i == 1 || i == 2 || i == 4 { a = a + 1; } if i == 2 || i == 4 || i == 5 { b = b + 1; }
                let theta = f64_mul(PB_TAU, ps_number(a, 24)); let phi = f64_sub(f64_mul(PB_PI, ps_number(b, 12)), PB_HALF_PI);
                let x = f64_mul(f64_cos(phi), f64_cos(theta)); let y = f64_mul(f64_cos(phi), f64_sin(theta)); let z = f64_sin(phi);
                ps_vertex(data + at * 36, x, y, z, x, y, z, 0x3f800000, 0x3f800000, 0x3f800000); at = at + 1; i = i + 1;
            }
            lon = lon + 1;
        }
        lat = lat + 1;
    }
    ps_ball_mesh = ps_new_mesh(data, at); syscall(11, data, at * 36, 0, 0, 0, 0);
    data = alloc(24 * 12 * 36); at = 0; let segment = 0;
    while segment < 24 {
        let i = 0;
        while i < 12 {
            let a = segment; let z = -1; let centre = 0;
            if i < 6 { if i == 1 || i == 2 || i == 4 { a = a + 1; } if i == 2 || i == 4 || i == 5 { z = 1; } }
            else { if i >= 9 { z = 1; } if i % 3 == 0 { centre = 1; } if i % 3 == 2 { a = a + 1; } }
            let theta = f64_mul(PB_TAU, ps_number(a, 24)); let x = f64_cos(theta); let y = f64_sin(theta);
            let nx = x; let ny = y; let nz = 0;
            if i >= 6 { nx = 0; ny = 0; nz = f64_from_i64(z); } if centre { x = 0; y = 0; }
            ps_vertex(data + at * 36, x, y, f64_from_i64(z), nx, ny, nz, 0x3f800000, 0x3f800000, 0x3f800000); at = at + 1; i = i + 1;
        }
        segment = segment + 1;
    }
    ps_tyre_mesh = ps_new_mesh(data, at); syscall(11, data, at * 36, 0, 0, 0, 0); return 0;
}

fn ps_draw(mesh, matrix, first, count, r, g, b) {
    let i = 0; while i < 16 { gui__put32(ps_gpu_model + i * 4, pb_f64_to_f32(pb_vget(matrix, i))); i = i + 1; }
    ps_require(render_matrix(ps_material, 0, "uModel", ps_gpu_model));
    gui__put32(ps_tint, ps_float(r, 100)); gui__put32(ps_tint + 4, ps_float(g, 100)); gui__put32(ps_tint + 8, ps_float(b, 100)); gui__put32(ps_tint + 12, 0x3f800000);
    render_gl(ps_device, "glUniform4fv", render_uniform(ps_material, 0, "uTint"), 1, ps_tint, 0, 0, 0);
    return ps_require(render_mesh_draw(mesh, ps_material, 0, first, count));
}

fn ps_box_matrix(x, y, z, hx, hy, hz) {
    ps_identity(ps_draw_model);
    // Arguments are centre then half-extents; retain the shared draw matrix.
    pb_vset(ps_draw_model, 0, hx); pb_vset(ps_draw_model, 5, hy); pb_vset(ps_draw_model, 10, hz);
    pb_vset(ps_draw_model, 12, x); pb_vset(ps_draw_model, 13, y); pb_vset(ps_draw_model, 14, z); return ps_draw_model;
}

fn ps_capture_png(fd, data, width, height) {
    let library = ffi_open("libpng16.so.16"); let libc = ffi_open("libc.so.6");
    if !library || !libc { pl_print(2, "PNG capture requires libpng16.so.16 and libc.\n"); return 0; }
    let write = ffi_symbol(library, "png_image_write_to_stdio"); let open = ffi_symbol(libc, "fdopen"); let flush = ffi_symbol(libc, "fflush"); let close = ffi_symbol(libc, "fclose");
    if !write || !open || !flush || !close { pl_print(2, "PNG capture symbols unavailable.\n"); return 0; }
    let copy = syscall(32, fd, 0, 0, 0, 0, 0); if copy < 0 { return 0; }
    let stream = ffi_call(open, copy, "wb", 0, 0, 0, 0); if !stream { syscall(3, copy, 0, 0, 0, 0, 0); return 0; }
    let image = alloc(104); pb_zero(image, 104); pb_put32(image + 8, 1); pb_put32(image + 12, width); pb_put32(image + 16, height); pb_put32(image + 20, 2);
    // libpng's simplified API accepts a negative stride for bottom-up GL RGB.
    let ok = ffi_call_i32(write, image, stream, 0, data, -width * 3, 0);
    if !ok { pl_print(2, "PNG capture failed: "); pl_print(2, image + 36); pl_print(2, "\n"); }
    if ffi_call_i32(flush, stream, 0, 0, 0, 0, 0) { ok = 0; }
    if ffi_call_i32(close, stream, 0, 0, 0, 0, 0) { ok = 0; }
    syscall(11, image, 104, 0, 0, 0, 0); let dlclose = ffi_symbol(libc, "dlclose");
    if dlclose { ffi_call_i32(dlclose, library, 0, 0, 0, 0, 0); ffi_call_i32(dlclose, libc, 0, 0, 0, 0, 0); } return ok;
}

fn ps_rgb_target(width, height) {
    let target = render_depth_target(ps_device, width, height); if !target { return 0; }
    let p = load64(ps_device + 24); gui__put32(p, 0); render_gl(ps_device, "glGenTextures", 1, p, 0, 0, 0, 0);
    let color = render_track(ps_device, 4, gui__u32(p)); if !color { return 0; }
    render_gl(ps_device, "glBindTexture", 0x0de1, color, 0, 0, 0, 0);
    let args = alloc(88); pb_zero(args, 88); store64(args, 0x0de1); store64(args + 16, 0x8051); store64(args + 24, width); store64(args + 32, height); store64(args + 48, 0x1907); store64(args + 56, 0x1401);
    ffi_call_words(gui_gl_cached_proc(load64(ps_device), "glTexImage2D"), args); syscall(11, args, 88, 0, 0, 0, 0);
    render_gl(ps_device, "glTexParameteri", 0x0de1, 0x2801, 0x2600, 0, 0, 0); render_gl(ps_device, "glTexParameteri", 0x0de1, 0x2800, 0x2600, 0, 0, 0);
    render_gl(ps_device, "glBindFramebuffer", 0x8d40, load64(target + 16), 0, 0, 0, 0);
    render_gl(ps_device, "glFramebufferTexture2D", 0x8d40, 0x8ce0, 0x0de1, color, 0, 0);
    render_gl(ps_device, "glDrawBuffer", 0x8ce0, 0, 0, 0, 0, 0); render_gl(ps_device, "glReadBuffer", 0x8ce0, 0, 0, 0, 0, 0);
    if render_gl(ps_device, "glCheckFramebufferStatus", 0x8d40, 0, 0, 0, 0, 0) != 0x8cd5 { return 0; }
    return target;
}
