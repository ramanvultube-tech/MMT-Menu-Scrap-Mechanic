typedef unsigned long long U;typedef unsigned int I;typedef unsigned char B;typedef unsigned short W;
#define EXPORT __declspec(dllexport)
#define Q(p,o) (*(U*)((B*)(p)+(o)))
typedef struct{char data[16];U size,cap;} Str;
typedef struct{void**vt;U action;} Callback;
static U base;
#include "ConsoleSafeLaunch.h"
static void copy(void*d,const void*s,U n){for(U i=0;i<n;i++)((B*)d)[i]=((const B*)s)[i];}
static Str string(const char*s){Str v={{0},0,15};while(s[v.size])v.size++;if(v.size<16)copy(v.data,s,v.size+1);else{Q(v.data,0)=(U)s;v.cap=v.size;}return v;}
static void*clone(Callback*c,void*out){copy(out,c,sizeof(*c));return out;}
static void*kind(){return 0;}
static void destroy(Callback*c,B release){if(release)((void(*)(void*))(base+0xbee866))(c);}
static void*target(Callback*c){return(B*)c+8;}
static const W*systemShell(){
 static W path[1024];void*kernel=((void*(*)(const W*))Q((void*)base,0xcf04a0))(L"kernel32.dll");
 void*fn=kernel?((void*(*)(void*,const char*))Q((void*)base,0xcf06c8))(kernel,"GetSystemDirectoryW"):0;
 I n=fn?((I(*)(W*,I))fn)(path,960):0;if(!n||n>=960)return 0;
 const W*s=L"\\WindowsPowerShell\\v1.0\\powershell.exe";while(*s)path[n++]=*s++;path[n]=0;return path;
}
// Adds the playtest action to the editor's native filename menu.
typedef unsigned short Wide;
typedef U (*ShellExecute)(void *, const Wide *, const Wide *, const Wide *, const Wide *, int);

static void testMessage(const Wide *message)
{
    ((int (*)(void *, const Wide *, const Wide *, unsigned int))Q((void *)(base + 0xcf0e18), 0))(
        0, message, L"Tile Maker Test", 0x30
    );
}

static Wide *appendTestArgument(Wide *output, const Wide *option)
{
    while (*option) *output++ = *option++;
    return output;
}

static void launchTileTest(void)
{
    void *context = (void *)Q((void *)(base + 0x11a78f8), 0);
    void *tile = context ? (void *)Q(context, 0x28) : 0;
    if (!tile) {
        testMessage(L"Open and save a tile before starting a test.");
        return;
    }
    Str path;
    ((void (*)(void *, Str *))(base + 0x939520))(tile, &path);
    const char *utf8 = path.cap > 15 ? (const char *)Q(path.data, 0) : path.data;
    static Wide module[1024];I moduleLength=((I(*)(void*,Wide*,I))Q((void*)base,0xcf0478))(0,module,1024);
    if(!moduleLength||moduleLength>=1024){testMessage(L"Cannot locate the Tile Maker executable.");return;}
    while(moduleLength&&module[moduleLength-1]!='\\'&&module[moduleLength-1]!='/')moduleLength--;
    if(!moduleLength){testMessage(L"Cannot locate the Tile Maker executable folder.");return;}
    module[moduleLength]=0;
    static Wide parameters[3072];Wide*start=appendTestArgument(parameters,L"-NoProfile -STA -ExecutionPolicy Bypass -File ");
    *start++='"';start=appendTestArgument(start,module);start=appendTestArgument(start,L"MMTTileTest.ps1\" -TilePath ");*start++='"';
    unsigned int prefixLength=(unsigned int)(start-parameters);
    int valid = path.size > 0 && path.size <= 1024;
    for (U i = 0; valid && i < path.size; ++i) {
        // A Windows path cannot contain these. Refuse ambiguous engine strings.
        if (utf8[i] == '"' || (B)utf8[i] < 32) valid = 0;
    }
    int count = 0;
    if (valid) {
        count = ((int (*)(unsigned int, unsigned int, const char *, int, Wide *, int))
            Q((void *)(base + 0xcf0700), 0))(65001, 8, utf8, (int)path.size,
                parameters + prefixLength, 1024);
    }
    ((void (*)(Str *))(base + 0x1b8850))(&path);
    if (count <= 0) {
        testMessage(L"Save the tile as a .tile file before starting a test.");
        return;
    }
    Wide *next = parameters + prefixLength + count;
    *next++ = '"';

    // Read the Ground Material window's applied resource path from the active terrain scene.
    const B *ground = (const B *)Q(context, 0xa8);
    if (ground) {
        const Str *material = (const Str *)(ground + 0x48);
        const char *resource = material->cap > 15 ? (const char *)Q(material->data, 0) : material->data;
        int safe = material->size > 0 && material->size <= 192;
        for (U i = 0; safe && i < material->size; ++i) {
            B letter = (B)resource[i];
            safe = letter >= 32 && letter <= 126 && letter != '"';
        }
        if (safe) {
            next = appendTestArgument(next, L" -TerrainMaterialSet \"");
            for (U i = 0; i < material->size; ++i) *next++ = (B)resource[i];
            *next++ = '"';
        }
    }

    I voxelMaterial = *(const I *)(base + 0x11437a8);
    if (voxelMaterial <= 127) {
        next = appendTestArgument(next, L" -VoxelMaterialIndex ");
        if (voxelMaterial >= 100) *next++ = (Wide)('0' + voxelMaterial / 100);
        if (voxelMaterial >= 10) *next++ = (Wide)('0' + voxelMaterial / 10 % 10);
        *next++ = (Wide)('0' + voxelMaterial % 10);
    }
    // The renderer owns the active Tile Maker preview sky (0 outdoor, 1 indoor).
    void *renderer = (void *)Q((void *)(base + 0x113b0a0), 0);
    if (renderer) {
        I mode = *(I *)((B *)renderer + 0x11420);
        if (mode <= 1) {
            next = appendTestArgument(next, L" -SkyMode ");
            *next++ = (Wide)('0' + mode);
        }
    }
    *next = 0;
    const Wide*shell=systemShell();if(!shell){testMessage(L"Cannot locate Windows PowerShell.");return;}
    if(!MMTLaunchNoConsole(base,0xcf04a0,0xcf06c8,shell,parameters))testMessage(L"The Tile Maker test launcher could not start.");
}

static void testInvoke(Callback *unused)
{
    launchTileTest();
}

static void *testMethods[6];

EXPORT void *CreateTestToolbar(void *menu, U imageBase)
{
    base = imageBase;
    void *group = ((void *(*)(void *))(base + 0x8fdad0))(menu);

    void *context = (void *)Q((void *)(base + 0x11a78f8), 0);
    B enabled = context && Q(context, 0x28);
    Str tooltip = string("");
    Str icon = string("$GAME_DATA/Gui/Editor/ed_icon_play.png");

    testMethods[0] = clone;
    testMethods[1] = clone;
    testMethods[2] = testInvoke;
    testMethods[3] = kind;
    testMethods[4] = destroy;
    testMethods[5] = target;
    Callback targetFunction = { testMethods, 0 };
    B callback[64] = { 0 };
    copy(callback, &targetFunction, sizeof(targetFunction));
    Q(callback, 56) = (U)callback;

    // Add a native icon item before the arrow and filename are appended.
    void *item = ((void *(*)(void *, Str *, Str *, void *, B))(base + 0x9bceb0))(
        menu, &tooltip, &icon, callback, enabled
    );

    // The first string is the visible title. The icon-item builder sets the second.
    ((void (*)(void *, const char *, U))(base + 0x1b7d90))(item, "Test", 4);
    return group;
}


int DllMainCRTStartup(void*a,unsigned long b,void*c){return 1;}
void*memcpy(void*d,const void*s,U n){copy(d,s,n);return d;}
int _fltused;

void*memset(void*p,int v,U n){volatile B*a=p;for(U i=0;i<n;i++)a[i]=(B)v;return p;}
