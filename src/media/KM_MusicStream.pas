unit KM_MusicStream;
{$I KaM_Remake.inc}
interface
uses
  Classes, SyncObjs,
  OpenAL;

// Streams a music file through an OpenAL source, decoding on its own thread so that
// music keeps playing while the main thread is busy (e.g. loading a map).
// Mirrors the parts of the BASS channel API used by TKMMusicLib.
// Decoders are loaded at runtime: libvorbisfile (OGG), libmpg123 (MP1/MP2/MP3), WAV is built in.
// OpenAL must be initialised (context current) before a stream is created, see TKMSoundPlayer

const
  STREAM_BUFFER_COUNT = 4;
  STREAM_BUFFER_SIZE = 32 * 1024; // ~185ms of 44.1kHz stereo 16bit

type
  TKMAudioDecoder = class
  protected
    fChannels: Integer;
    fRate: Integer;
    fBits: Integer;
  public
    // Returns amount of bytes written into aBuffer, 0 at the end of the file or on error
    function Read(aBuffer: PByte; aSize: Integer): Integer; virtual; abstract;
    property Channels: Integer read fChannels;
    property Rate: Integer read fRate;
    property Bits: Integer read fBits;
  end;

  TKMStreamState = (ssStopped, ssPlaying, ssPaused);

  TKMMusicStream = class(TThread)
  private
    fLock: TCriticalSection;
    fWake: TEvent;
    fSource: TALuint;
    fBuffers: array [0..STREAM_BUFFER_COUNT - 1] of TALuint;
    fData: array [0..STREAM_BUFFER_SIZE - 1] of Byte; // Guarded by fLock
    fDecoder: TKMAudioDecoder;
    fState: TKMStreamState;
    fGain: Single;
    fSlideFrom, fSlideTo: Single;
    fSlideStarted: Cardinal;
    fSlideTime: Integer; // 0 when not sliding
    fPlayedBuffers: Integer;
    function FillBuffer(aBuffer: TALuint): Boolean;
    procedure ApplyGain(aGain: Single);
    procedure CloseStream;
    procedure Update;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;

    function Play(const aFileName: UnicodeString; aGain: Single): Boolean;
    procedure Stop;
    procedure Pause;
    procedure Resume;
    procedure SetGain(aGain: Single); // Cancels any slide in progress
    function GetGain: Single;
    procedure SlideGain(aGain: Single; aTime: Integer);
    function IsStopped: Boolean;
    property PlayedBuffers: Integer read fPlayedBuffers; // For diagnostics and tests
  end;

// Returns nil if the file can not be decoded
function OpenAudioDecoder(const aFileName: UnicodeString): TKMAudioDecoder;


implementation
uses
  SysUtils, Math, DynLibs, CTypes,
  KM_Log, KM_CommonUtils;

const
  {$IFDEF MSWINDOWS}
  VORBISFILE_NAMES: array [0..1] of string = ('vorbisfile.dll', 'libvorbisfile-3.dll');
  MPG123_NAMES: array [0..1] of string = ('libmpg123-0.dll', 'mpg123.dll');
  {$ELSE}
  // Android ships unversioned names
  VORBISFILE_NAMES: array [0..1] of string = ('libvorbisfile.so.3', 'libvorbisfile.so');
  MPG123_NAMES: array [0..1] of string = ('libmpg123.so.0', 'libmpg123.so');
  {$ENDIF}

{ libvorbisfile }
type
  // We do not use src\ext\OggVorbis here: its "long" and "size_t" are 32bit, which is wrong on 64bit Unix
  TOvCallbacks = record
    Read: function(aPtr: Pointer; aSize, aCount: csize_t; aSource: Pointer): csize_t; cdecl;
    Seek: function(aSource: Pointer; aOffset: cint64; aWhence: cint): cint; cdecl;
    Close: function(aSource: Pointer): cint; cdecl;
    Tell: function(aSource: Pointer): clong; cdecl;
  end;

  POvInfo = ^TOvInfo;
  TOvInfo = record // Head of vorbis_info
    Version: cint;
    Channels: cint;
    Rate: clong;
  end;

var
  fLibrariesLoaded: Boolean;
  VorbisLib: TLibHandle = NilHandle;
  ov_open_callbacks: function(aSource, aFile, aInitial: Pointer; aBytes: clong; aCallbacks: TOvCallbacks): cint; cdecl;
  ov_info: function(aFile: Pointer; aLink: cint): POvInfo; cdecl;
  ov_read: function(aFile, aBuffer: Pointer; aLength, aBigEndian, aWord, aSigned: cint; aBitStream: pcint): clong; cdecl;
  ov_clear: function(aFile: Pointer): cint; cdecl;

{ libmpg123 }
const
  MPG123_OK = 0;
  MPG123_NEW_FORMAT = -11;
  MPG123_MONO_STEREO = 3; // MPG123_MONO or MPG123_STEREO
  MPG123_ENC_SIGNED_16 = $D0;

var
  Mpg123Lib: TLibHandle = NilHandle;
  mpg123_init: function: cint; cdecl;
  mpg123_new: function(aDecoder: PAnsiChar; aError: pcint): Pointer; cdecl;
  mpg123_delete: procedure(aHandle: Pointer); cdecl;
  mpg123_open: function(aHandle: Pointer; aPath: PAnsiChar): cint; cdecl;
  mpg123_close: function(aHandle: Pointer): cint; cdecl;
  mpg123_format_none: function(aHandle: Pointer): cint; cdecl;
  mpg123_format: function(aHandle: Pointer; aRate: clong; aChannels, aEncodings: cint): cint; cdecl;
  mpg123_getformat: function(aHandle: Pointer; var aRate: clong; var aChannels, aEncoding: cint): cint; cdecl;
  mpg123_read: function(aHandle, aBuffer: Pointer; aSize: csize_t; var aDone: csize_t): cint; cdecl;


function LoadFirstLibrary(const aNames: array of string): TLibHandle;
var
  I: Integer;
begin
  Result := NilHandle;
  for I := Low(aNames) to High(aNames) do
  begin
    Result := LoadLibrary(aNames[I]);
    if Result <> NilHandle then Exit;
  end;
  gLog.AddTime('Music: can not load ' + aNames[Low(aNames)]);
end;


procedure LoadDecoderLibraries;
begin
  if fLibrariesLoaded then Exit;
  fLibrariesLoaded := True;

  VorbisLib := LoadFirstLibrary(VORBISFILE_NAMES);
  if VorbisLib <> NilHandle then
  begin
    Pointer(@ov_open_callbacks) := GetProcedureAddress(VorbisLib, 'ov_open_callbacks');
    Pointer(@ov_info) := GetProcedureAddress(VorbisLib, 'ov_info');
    Pointer(@ov_read) := GetProcedureAddress(VorbisLib, 'ov_read');
    Pointer(@ov_clear) := GetProcedureAddress(VorbisLib, 'ov_clear');
  end;

  Mpg123Lib := LoadFirstLibrary(MPG123_NAMES);
  if Mpg123Lib <> NilHandle then
  begin
    Pointer(@mpg123_init) := GetProcedureAddress(Mpg123Lib, 'mpg123_init');
    Pointer(@mpg123_new) := GetProcedureAddress(Mpg123Lib, 'mpg123_new');
    Pointer(@mpg123_delete) := GetProcedureAddress(Mpg123Lib, 'mpg123_delete');
    Pointer(@mpg123_open) := GetProcedureAddress(Mpg123Lib, 'mpg123_open');
    Pointer(@mpg123_close) := GetProcedureAddress(Mpg123Lib, 'mpg123_close');
    Pointer(@mpg123_format_none) := GetProcedureAddress(Mpg123Lib, 'mpg123_format_none');
    Pointer(@mpg123_format) := GetProcedureAddress(Mpg123Lib, 'mpg123_format');
    Pointer(@mpg123_getformat) := GetProcedureAddress(Mpg123Lib, 'mpg123_getformat');
    Pointer(@mpg123_read) := GetProcedureAddress(Mpg123Lib, 'mpg123_read');
    mpg123_init; // Required by libmpg123 older than 1.30
  end;
end;


type
  TKMOggDecoder = class(TKMAudioDecoder)
  private
    fStream: TFileStream;
    fVorbisFile: array [0..4095] of Int64; // Opaque OggVorbis_File, less than 1kb in practice
    fIsOpen: Boolean;
  public
    constructor Create(const aFileName: UnicodeString);
    destructor Destroy; override;
    function Read(aBuffer: PByte; aSize: Integer): Integer; override;
  end;

  TKMMpegDecoder = class(TKMAudioDecoder)
  private
    fHandle: Pointer;
  public
    constructor Create(const aFileName: UnicodeString);
    destructor Destroy; override;
    function Read(aBuffer: PByte; aSize: Integer): Integer; override;
  end;

  // Uncompressed 8/16bit PCM only
  TKMWavDecoder = class(TKMAudioDecoder)
  private
    fStream: TFileStream;
    fDataLeft: Int64;
  public
    constructor Create(const aFileName: UnicodeString);
    destructor Destroy; override;
    function Read(aBuffer: PByte; aSize: Integer): Integer; override;
  end;


{ TKMOggDecoder }
function OggRead(aPtr: Pointer; aSize, aCount: csize_t; aSource: Pointer): csize_t; cdecl;
var
  bytesRead: Integer;
begin
  Result := 0;
  if aSize = 0 then Exit;
  bytesRead := TStream(aSource).Read(aPtr^, aSize * aCount);
  if bytesRead > 0 then
    Result := csize_t(bytesRead) div aSize;
end;


function OggSeek(aSource: Pointer; aOffset: cint64; aWhence: cint): cint; cdecl;
const
  ORIGIN: array [0..2] of TSeekOrigin = (soBeginning, soCurrent, soEnd); // SEEK_SET, SEEK_CUR, SEEK_END
begin
  Result := -1;
  if (aWhence < 0) or (aWhence > 2) then Exit;
  TStream(aSource).Seek(aOffset, ORIGIN[aWhence]);
  Result := 0;
end;


function OggTell(aSource: Pointer): clong; cdecl;
begin
  Result := TStream(aSource).Position;
end;


constructor TKMOggDecoder.Create(const aFileName: UnicodeString);
var
  callbacks: TOvCallbacks;
  info: POvInfo;
begin
  inherited Create;

  if VorbisLib = NilHandle then
    raise Exception.Create('libvorbisfile is not available');

  fStream := TFileStream.Create(aFileName, fmOpenRead or fmShareDenyNone);

  callbacks.Read := OggRead;
  callbacks.Seek := OggSeek;
  callbacks.Close := nil; // We free the stream ourselves
  callbacks.Tell := OggTell;

  if ov_open_callbacks(fStream, @fVorbisFile, nil, 0, callbacks) <> 0 then
    raise Exception.Create('Not an Ogg Vorbis file');
  fIsOpen := True;

  info := ov_info(@fVorbisFile, -1);
  fChannels := info.Channels;
  fRate := info.Rate;
  fBits := 16;
end;


destructor TKMOggDecoder.Destroy;
begin
  if fIsOpen then
    ov_clear(@fVorbisFile);
  fStream.Free;

  inherited;
end;


function TKMOggDecoder.Read(aBuffer: PByte; aSize: Integer): Integer;
var
  bytesRead: clong;
  bitStream: cint;
  tries: Integer;
begin
  Result := 0;
  tries := 0;
  // ov_read returns at most one packet per call
  while Result < aSize do
  begin
    bytesRead := ov_read(@fVorbisFile, @aBuffer[Result], aSize - Result, 0, 2, 1, @bitStream);
    if bytesRead > 0 then
      Inc(Result, bytesRead)
    else
    begin
      Inc(tries);
      // 0 is the end of file, negative values are recoverable holes in the data
      if (bytesRead = 0) or (tries > 16) then Break;
    end;
  end;
end;


{ TKMMpegDecoder }
constructor TKMMpegDecoder.Create(const aFileName: UnicodeString);
const
  RATES: array [0..8] of Integer = (8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000);
var
  I: Integer;
  rate: clong;
  channels, encoding: cint;
begin
  inherited Create;

  if Mpg123Lib = NilHandle then
    raise Exception.Create('libmpg123 is not available');

  fHandle := mpg123_new(nil, nil);
  if fHandle = nil then
    raise Exception.Create('Can not create mpg123 handle');

  // Always output signed 16bit
  mpg123_format_none(fHandle);
  for I := Low(RATES) to High(RATES) do
    mpg123_format(fHandle, RATES[I], MPG123_MONO_STEREO, MPG123_ENC_SIGNED_16);

  if (mpg123_open(fHandle, PAnsiChar(UTF8Encode(aFileName))) <> MPG123_OK)
  or (mpg123_getformat(fHandle, rate, channels, encoding) <> MPG123_OK) then
    raise Exception.Create('Not an MPEG audio file');

  fChannels := channels;
  fRate := rate;
  fBits := 16;

  // All buffers queued on an OpenAL source must share one format, so keep it for the whole file.
  // mpg123 converts to it if the channels or rate change mid-file (MPG123_NEW_FORMAT)
  mpg123_format_none(fHandle);
  mpg123_format(fHandle, rate, channels, MPG123_ENC_SIGNED_16); // MPG123_MONO = 1, MPG123_STEREO = 2
end;


destructor TKMMpegDecoder.Destroy;
begin
  if fHandle <> nil then
  begin
    mpg123_close(fHandle);
    mpg123_delete(fHandle);
  end;

  inherited;
end;


function TKMMpegDecoder.Read(aBuffer: PByte; aSize: Integer): Integer;
var
  done: csize_t;
  res: cint;
begin
  Result := 0;
  repeat
    done := 0;
    res := mpg123_read(fHandle, @aBuffer[Result], aSize - Result, done);
    Inc(Result, done);
  until (Result >= aSize) or ((res <> MPG123_OK) and (res <> MPG123_NEW_FORMAT));
end;


{ TKMWavDecoder }
constructor TKMWavDecoder.Create(const aFileName: UnicodeString);
var
  id: array [0..3] of AnsiChar;
  chunkSize: Cardinal;
  next: Int64;
  format: packed record
    Tag, Channels: Word;
    Rate, BytesPerSec: Cardinal;
    BlockAlign, Bits: Word;
  end;
begin
  inherited Create;

  fStream := TFileStream.Create(aFileName, fmOpenRead or fmShareDenyNone);

  fStream.ReadBuffer(id, 4);
  fStream.Seek(4, soCurrent); // RIFF size
  if id <> 'RIFF' then
    raise Exception.Create('Not a WAV file');
  fStream.ReadBuffer(id, 4);
  if id <> 'WAVE' then
    raise Exception.Create('Not a WAV file');

  FillChar(format, SizeOf(format), #0);
  while fStream.Position + 8 <= fStream.Size do
  begin
    fStream.ReadBuffer(id, 4);
    fStream.ReadBuffer(chunkSize, 4);
    next := fStream.Position + chunkSize + (chunkSize and 1); // Chunks are word aligned
    if id = 'fmt ' then
      fStream.ReadBuffer(format, SizeOf(format))
    else
    if id = 'data' then
    begin
      fDataLeft := chunkSize;
      Break;
    end;
    fStream.Position := next;
  end;

  if (format.Tag <> 1) or not (format.Bits in [8, 16]) then
    raise Exception.Create('Only PCM WAV files are supported');

  fChannels := format.Channels;
  fRate := format.Rate;
  fBits := format.Bits;
end;


destructor TKMWavDecoder.Destroy;
begin
  fStream.Free;

  inherited;
end;


function TKMWavDecoder.Read(aBuffer: PByte; aSize: Integer): Integer;
begin
  Result := fStream.Read(aBuffer^, Min(aSize, fDataLeft));
  Dec(fDataLeft, Result);
end;


function OpenAudioDecoder(const aFileName: UnicodeString): TKMAudioDecoder;
var
  ext: string;
begin
  Result := nil;
  ext := LowerCase(ExtractFileExt(aFileName));
  try
    if ext = '.ogg' then
      Result := TKMOggDecoder.Create(aFileName)
    else
    if (ext = '.mp3') or (ext = '.mp2') or (ext = '.mp1') then
      Result := TKMMpegDecoder.Create(aFileName)
    else
    if ext = '.wav' then
      Result := TKMWavDecoder.Create(aFileName);

    if (Result <> nil) and not (Result.Channels in [1, 2]) then
      raise Exception.Create('Only mono and stereo are supported');
  except
    on E: Exception do
    begin
      FreeAndNil(Result);
      gLog.AddTime('Music: can not open "' + AnsiString(aFileName) + '": ' + E.Message);
    end;
  end;
end;


{ TKMMusicStream }
constructor TKMMusicStream.Create;
begin
  fLock := TCriticalSection.Create;
  fWake := TEvent.Create(nil, False, False, '');
  fGain := 1;

  alGenSources(1, @fSource);
  alGenBuffers(STREAM_BUFFER_COUNT, @fBuffers[0]);
  // Music must not be affected by the listener position, which follows the game camera
  alSourcei(fSource, AL_SOURCE_RELATIVE, AL_TRUE);
  alSource3f(fSource, AL_POSITION, 0, 0, 0);
  alSourcef(fSource, AL_ROLLOFF_FACTOR, 0);

  LoadDecoderLibraries; // Not at unit initialization, we need gLog

  inherited Create(False);
end;


destructor TKMMusicStream.Destroy;
begin
  Terminate;
  fWake.SetEvent;
  WaitFor;

  // The sound player destroys the OpenAL context (and everything in it) before music is freed
  if alcGetCurrentContext() <> nil then
  begin
    CloseStream;
    alDeleteSources(1, @fSource);
    alDeleteBuffers(STREAM_BUFFER_COUNT, @fBuffers[0]);
  end;
  FreeAndNil(fDecoder);

  fWake.Free;
  fLock.Free;

  inherited;
end;


// Decode the next part of the file into aBuffer and queue it
function TKMMusicStream.FillBuffer(aBuffer: TALuint): Boolean;
var
  size: Integer;
  format: TALenum;
begin
  size := fDecoder.Read(@fData[0], STREAM_BUFFER_SIZE);
  Result := size > 0;
  if not Result then Exit;

  if fDecoder.Channels = 1 then
    format := IfThen(fDecoder.Bits = 8, AL_FORMAT_MONO8, AL_FORMAT_MONO16)
  else
    format := IfThen(fDecoder.Bits = 8, AL_FORMAT_STEREO8, AL_FORMAT_STEREO16);

  alBufferData(aBuffer, format, @fData[0], size, fDecoder.Rate);
  alSourceQueueBuffers(fSource, 1, @aBuffer);
end;


procedure TKMMusicStream.ApplyGain(aGain: Single);
begin
  fGain := aGain;
  alSourcef(fSource, AL_GAIN, EnsureRange(aGain, 0, 1));
end;


procedure TKMMusicStream.CloseStream;
begin
  alSourceStop(fSource);
  alSourcei(fSource, AL_BUFFER, 0); // Unqueues all buffers
  FreeAndNil(fDecoder);
  fState := ssStopped;
end;


function TKMMusicStream.Play(const aFileName: UnicodeString; aGain: Single): Boolean;
var
  I: Integer;
begin
  fLock.Enter;
  try
    CloseStream;
    fSlideTime := 0;
    ApplyGain(aGain);
    fPlayedBuffers := 0;

    fDecoder := OpenAudioDecoder(aFileName);
    Result := fDecoder <> nil;
    if not Result then Exit;

    for I := 0 to STREAM_BUFFER_COUNT - 1 do
      if not FillBuffer(fBuffers[I]) then Break;

    alSourcePlay(fSource);
    fState := ssPlaying;
  finally
    fLock.Leave;
  end;
  fWake.SetEvent;
end;


procedure TKMMusicStream.Stop;
begin
  fLock.Enter;
  try
    CloseStream;
    fSlideTime := 0;
  finally
    fLock.Leave;
  end;
end;


procedure TKMMusicStream.Pause;
begin
  fLock.Enter;
  try
    if fState = ssPlaying then
    begin
      alSourcePause(fSource);
      fState := ssPaused;
    end;
  finally
    fLock.Leave;
  end;
end;


procedure TKMMusicStream.Resume;
begin
  fLock.Enter;
  try
    if fState = ssPaused then
    begin
      alSourcePlay(fSource);
      fState := ssPlaying;
    end;
  finally
    fLock.Leave;
  end;
  fWake.SetEvent;
end;


procedure TKMMusicStream.SetGain(aGain: Single);
begin
  fLock.Enter;
  try
    fSlideTime := 0;
    ApplyGain(aGain);
  finally
    fLock.Leave;
  end;
end;


function TKMMusicStream.GetGain: Single;
begin
  fLock.Enter;
  try
    Result := fGain;
  finally
    fLock.Leave;
  end;
end;


procedure TKMMusicStream.SlideGain(aGain: Single; aTime: Integer);
begin
  fLock.Enter;
  try
    if aTime <= 0 then
    begin
      fSlideTime := 0;
      ApplyGain(aGain);
    end
    else
    begin
      fSlideFrom := fGain;
      fSlideTo := aGain;
      fSlideStarted := TimeGet;
      fSlideTime := aTime;
    end;
  finally
    fLock.Leave;
  end;
  fWake.SetEvent;
end;


function TKMMusicStream.IsStopped: Boolean;
begin
  fLock.Enter;
  try
    Result := fState = ssStopped;
  finally
    fLock.Leave;
  end;
end;


procedure TKMMusicStream.Update;
var
  processed, queued, sourceState: TALint;
  buffer: TALuint;
  progress: Single;
begin
  if fSlideTime > 0 then
  begin
    progress := Min(TimeSince(fSlideStarted) / fSlideTime, 1);
    ApplyGain(fSlideFrom + (fSlideTo - fSlideFrom) * progress);
    if progress >= 1 then
      fSlideTime := 0;
  end;

  if fState <> ssPlaying then Exit;

  processed := 0;
  alGetSourcei(fSource, AL_BUFFERS_PROCESSED, @processed);
  while processed > 0 do
  begin
    alSourceUnqueueBuffers(fSource, 1, @buffer);
    Inc(fPlayedBuffers);
    FillBuffer(buffer);
    Dec(processed);
  end;

  alGetSourcei(fSource, AL_SOURCE_STATE, @sourceState);
  if sourceState <> AL_PLAYING then
  begin
    alGetSourcei(fSource, AL_BUFFERS_QUEUED, @queued);
    if queued > 0 then
      alSourcePlay(fSource) // We were too slow to refill and the source ran dry
    else
      CloseStream; // End of the track
  end;
end;


procedure TKMMusicStream.Execute;
begin
  // Decoders may trigger FPU exceptions which FPC has enabled by default
  SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);

  while not Terminated do
  begin
    fWake.WaitFor(20);
    fLock.Enter;
    try
      if not Terminated and (alcGetCurrentContext() <> nil) then
      try
        Update;
      except
        // An unhandled exception would end the thread and music would die silently
        on E: Exception do
        begin
          gLog.AddTime('Music: streaming error: ' + E.Message);
          CloseStream;
        end;
      end;
    finally
      fLock.Leave;
    end;
  end;
end;

end.
