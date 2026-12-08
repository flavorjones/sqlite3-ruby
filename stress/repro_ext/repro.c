#include <ruby.h>

static VALUE
call_proc(VALUE proc)
{
    return rb_funcall(proc, rb_intern("call"), 0);
}

/* Like sqlite3-ruby's callbacks: C code calls a Ruby proc under rb_protect. */
static VALUE
protected_call(VALUE self, VALUE proc)
{
    int state;
    VALUE result = rb_protect(call_proc, proc, &state);
    if (state) { rb_jump_tag(state); }
    return result;
}

/* The same without rb_protect. */
static VALUE
plain_call(VALUE self, VALUE proc)
{
    return call_proc(proc);
}

void
Init_repro(void)
{
#ifdef HAVE_RB_EXT_RACTOR_SAFE
    rb_ext_ractor_safe(true);
#endif
    VALUE mRepro = rb_define_module("Repro");
    rb_define_singleton_method(mRepro, "protected_call", protected_call, 1);
    rb_define_singleton_method(mRepro, "plain_call", plain_call, 1);
}
