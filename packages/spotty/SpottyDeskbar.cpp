// Spotty in Deskbar's tray, as a program running in the background shows
// itself: the mail daemon, the volume. Deskbar loads this add-on into its
// own process and asks it for a view, so it does no more than draw an
// icon and send Spotty what is chosen: a click summons Spotty, as
// Alt+Space does, and a secondary click opens a menu of Settings…, About
// and Quit. Spotty adds it when it starts and takes it away when it quits.
// Deskbar keeps its tray as archives: the view it is given is archived and
// made again from the archive, by the class's Instantiate, found by name in
// this add-on, so the class is exported and archivable.

#include <Bitmap.h>
#include <IconUtils.h>
#include <MenuItem.h>
#include <Messenger.h>
#include <Node.h>
#include <PopUpMenu.h>
#include <Roster.h>
#include <View.h>
#include <Window.h>

namespace {

const char* kSignature = "application/x-vnd.sente-spotty";
const char* kProgram = "/boot/system/apps/Spotty";
// The view's name, by which Spotty finds and removes the item.
const char* kName = "Spotty";
// guitype's message asking a program for its settings.
const uint32 kSettings = 'gset';
const uint32 kSummon = 'ssum';

}  // namespace

class _EXPORT SpottyItem : public BView {
 public:
  explicit SpottyItem(BRect frame) : BView(frame, kName, B_FOLLOW_NONE, B_WILL_DRAW) { LoadIcon(); }

  explicit SpottyItem(BMessage* archive) : BView(archive) { LoadIcon(); }

  // Out of the class, so it is in the add-on for BShelf to find by name.
  static BArchivable* Instantiate(BMessage* archive);

  status_t Archive(BMessage* archive, bool deep = true) const override {
    status_t status = BView::Archive(archive, deep);
    if (status == B_OK) status = archive->AddString("class", "SpottyItem");
    return status;
  }

  ~SpottyItem() override { delete icon_; }

 private:
  void LoadIcon() {
    icon_ = new BBitmap(Bounds(), B_RGBA32);
    // Spotty's own, from its program's file.
    BNode program(kProgram);
    if (BIconUtils::GetVectorIcon(&program, "BEOS:ICON", icon_) != B_OK) {
      delete icon_;
      icon_ = nullptr;
    }
  }

 public:
  void AttachedToWindow() override {
    BView::AttachedToWindow();
    AdoptParentColors();
    SetDrawingMode(B_OP_ALPHA);
    SetBlendingMode(B_PIXEL_ALPHA, B_ALPHA_OVERLAY);
  }

  void Draw(BRect) override {
    if (icon_ != nullptr) DrawBitmap(icon_, BPoint(0, 0));
  }

  void MouseDown(BPoint where) override {
    uint32 buttons = Window()->CurrentMessage()->GetInt32("buttons", B_PRIMARY_MOUSE_BUTTON);
    int32 modifiers = Window()->CurrentMessage()->GetInt32("modifiers", 0);
    if ((buttons & B_SECONDARY_MOUSE_BUTTON) == 0 && (modifiers & B_CONTROL_KEY) == 0) {
      Summon();
      return;
    }
    BPopUpMenu menu("Spotty", false, false);
    menu.AddItem(new BMenuItem("Show Spotty", new BMessage(kSummon)));
    menu.AddSeparatorItem();
    menu.AddItem(new BMenuItem("Settings" B_UTF8_ELLIPSIS, new BMessage(kSettings)));
    menu.AddItem(new BMenuItem("About Spotty", new BMessage(B_ABOUT_REQUESTED)));
    menu.AddSeparatorItem();
    menu.AddItem(new BMenuItem("Quit", new BMessage(B_QUIT_REQUESTED)));
    BMenuItem* chosen = menu.Go(ConvertToScreen(where), false, true);
    if (chosen == nullptr) return;
    uint32 what = chosen->Message()->what;
    if (what == kSummon)
      Summon();
    else
      BMessenger(kSignature).SendMessage(what);
  }

 private:
  // A start of Spotty, which Haiku hands to the one running as a summons.
  static void Summon() { be_roster->Launch(kSignature); }

  BBitmap* icon_ = nullptr;
};

BArchivable* SpottyItem::Instantiate(BMessage* archive) {
  if (!validate_instantiation(archive, "SpottyItem")) return nullptr;
  return new SpottyItem(archive);
}

extern "C" _EXPORT BView* instantiate_deskbar_item(float maxWidth, float maxHeight) {
  (void)maxWidth;
  return new SpottyItem(BRect(0, 0, maxHeight - 1, maxHeight - 1));
}
