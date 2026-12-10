// Alt+Space, from any program, summons Spotty: input_server gives every
// key to its filters before any window sees it, which is how Haiku binds
// its own keys for the whole system (switch_workspace's Ctrl+Alt and an
// arrow). A start of Spotty starts it the first time; after, Haiku hands
// it to the one running, which shows its palette or hides it.

#include <InputServerFilter.h>
#include <InterfaceDefs.h>
#include <Message.h>
#include <OS.h>
#include <Roster.h>

#include <new>

namespace {

const char* const kSignature = "application/x-vnd.sente-spotty";

// On a thread of its own: a first start loads a program, and input_server
// must not wait on it with the keyboard and mouse.
int32 summon(void*) {
  be_roster->Launch(kSignature);
  return 0;
}

class SpottyFilter : public BInputServerFilter {
 public:
  filter_result Filter(BMessage* message, BList*) override {
    if (message->what != B_KEY_DOWN) return B_DISPATCH_MESSAGE;
    int32 held = message->GetInt32("modifiers", 0) &
                 (B_COMMAND_KEY | B_CONTROL_KEY | B_OPTION_KEY | B_MENU_KEY | B_SHIFT_KEY);
    if (held != B_COMMAND_KEY || message->GetInt32("raw_char", 0) != ' ')
      return B_DISPATCH_MESSAGE;
    // A key held down repeats: one summons a press.
    if (message->GetInt32("be:key_repeat", 0) == 0) {
      thread_id thread = spawn_thread(summon, "summon Spotty", B_NORMAL_PRIORITY, nullptr);
      if (thread >= 0) resume_thread(thread);
    }
    return B_SKIP_MESSAGE;
  }
};

}  // namespace

extern "C" BInputServerFilter* instantiate_input_filter() {
  return new (std::nothrow) SpottyFilter();
}
