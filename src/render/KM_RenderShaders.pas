unit KM_RenderShaders;
{$I KaM_Remake.inc}
// All GLSL programs of the game. Stand in for the texture environment, alpha test and line smoothing of the fixed-function OpenGL
interface
uses
  dglOpenGL,
  KM_RenderMatrix;

type
  TKMShaderKind = (
    skFlat,       // Vertex color. Same as drawing without a texture
    skTexture,    // Texture * vertex color
    skMask,       // Vertex color * alpha of the texture. For the alpha-only textures (tfAlpha8), which have black for RGB in shaders
    skAlphaTest,  // Same as skTexture, but skips pixels with alpha <= AlphaRef. Same as glAlphaFunc(GL_GREATER, AlphaRef)
    skTeamColor,  // Sprite and its team color mask on top of it, in a single pass
    skLineSmooth  // Antialiased line, see TKMRenderBatch.AddLine
  );

  // Locations of the vertex attributes, same for all shaders
  // Some drivers let them alias attributes of the fixed-function OpenGL, so avoid those of glColor (3) and glTexCoord (8+)
  TKMShaderAttribute = (
    saPosition  = 0,
    saTexCoord  = 1,
    saTexCoord2 = 2,  // Team color mask
    saColor     = 6,
    saColor2    = 7   // Team color
  );

  TKMRenderShaders = class
  private type
    TKMShader = record
      Handle: Cardinal;
      LocMVP, LocAlphaRef: Integer;
    end;
  private
    fShaders: array [TKMShaderKind] of TKMShader;
    function Compile(aType: Cardinal; const aName, aPreamble, aSource: AnsiString): Cardinal;
    function Link(const aName: AnsiString; aVertexShader, aFragmentShader: Cardinal): TKMShader;
  public
    constructor Create(aGLES: Boolean);
    destructor Destroy; override;

    // aMVP depends on the vertices: TKMRenderMatrix.MVP for those kept in VBOs, Projection for those transformed by CPU
    procedure Use(aKind: TKMShaderKind; const aMVP: TKMMatrix4f; aAlphaRef: Single = 0);
    // Back to the fixed-function pipeline
    procedure Unuse;

    // Layout of the bound GL_ARRAY_BUFFER. Every enabled attribute has to be disabled after drawing
    class procedure EnableAttribute(aAttribute: TKMShaderAttribute; aSize: Integer; aType: Cardinal; aStride, aOffset: Integer); static;
    class procedure DisableAttribute(aAttribute: TKMShaderAttribute); static;
  end;

var
  gRenderShaders: TKMRenderShaders;


implementation
uses
  TypInfo, SysUtils,
  KM_CommonExceptions, KM_Log;

const
  // Sources are written in the common subset of GLSL ES 1.00 (GLES2 and newer) and GLSL 1.10 (OpenGL 2.0 and newer)
  // GL_ES is defined by the compiler
  PREAMBLE_GLES =
    '#version 100'#10 +
    '#ifdef GL_FRAGMENT_PRECISION_HIGH'#10 +
    'precision highp float;'#10 + // mediump is not enough for texture coordinates in a large atlas
    '#else'#10 +
    'precision mediump float;'#10 +
    '#endif'#10;

  PREAMBLE_GL =
    '#version 110'#10;

  VERTEX_SHADER =
    'uniform mat4 uMVP;'#10 +
    'attribute vec3 aPosition;'#10 +
    'attribute vec2 aTexCoord;'#10 +
    'attribute vec2 aTexCoord2;'#10 +
    'attribute vec4 aColor;'#10 +
    'attribute vec4 aColor2;'#10 +
    'varying vec2 vTexCoord;'#10 +
    'varying vec2 vTexCoord2;'#10 +
    'varying vec4 vColor;'#10 +
    'varying vec4 vColor2;'#10 +
    'void main() {'#10 +
    '  gl_Position = uMVP * vec4(aPosition, 1.0);'#10 +
    '  #ifndef GL_ES'#10 +
    '  gl_ClipVertex = vec4(aPosition, 1.0);'#10 + // For glClipPlane, until TKMRenderUI gets rid of it
    '  #endif'#10 +
    '  vTexCoord = aTexCoord;'#10 +
    '  vTexCoord2 = aTexCoord2;'#10 +
    '  vColor = aColor;'#10 +
    '  vColor2 = aColor2;'#10 +
    '}'#10;

  FRAGMENT_HEADER =
    'uniform sampler2D uTexture;'#10 +
    'uniform sampler2D uTexture2;'#10 +
    'uniform float uAlphaRef;'#10 +
    'varying vec2 vTexCoord;'#10 +
    'varying vec2 vTexCoord2;'#10 +
    'varying vec4 vColor;'#10 +
    'varying vec4 vColor2;'#10;

  FRAGMENT_SHADERS: array [TKMShaderKind] of AnsiString = (
    // skFlat
    'void main() {'#10 +
    '  gl_FragColor = vColor;'#10 +
    '}'#10,

    // skTexture
    'void main() {'#10 +
    '  gl_FragColor = texture2D(uTexture, vTexCoord) * vColor;'#10 +
    '}'#10,

    // skMask
    'void main() {'#10 +
    '  gl_FragColor = vec4(vColor.rgb, texture2D(uTexture, vTexCoord).a * vColor.a);'#10 +
    '}'#10,

    // skAlphaTest
    'void main() {'#10 +
    '  vec4 color = texture2D(uTexture, vTexCoord) * vColor;'#10 +
    '  if (color.a <= uAlphaRef) discard;'#10 +
    '  gl_FragColor = color;'#10 +
    '}'#10,

    // skTeamColor
    // Result of blending the mask over the base with (GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA),
    // un-premultiplied, so that it could be blended with the background by that same function
    'void main() {'#10 +
    '  vec4 base = texture2D(uTexture, vTexCoord) * vColor;'#10 +
    '  float mask = texture2D(uTexture2, vTexCoord2).a * vColor2.a;'#10 +
    '  float alpha = 1.0 - (1.0 - base.a) * (1.0 - mask);'#10 +
    '  vec3 color = mix(base.rgb * base.a, vColor2.rgb, mask);'#10 +
    '  gl_FragColor = vec4(color / max(alpha, 0.001), alpha);'#10 +
    '}'#10,

    // skLineSmooth
    // vTexCoord = (distance to the center line, half of the line width), vTexCoord2 = (distance to the start, line length). In pixels
    'void main() {'#10 +
    '  float side = clamp(vTexCoord.y + 0.5 - abs(vTexCoord.x), 0.0, 1.0);'#10 +
    '  float ends = clamp(min(vTexCoord2.x, vTexCoord2.y - vTexCoord2.x) + 0.5, 0.0, 1.0);'#10 +
    '  gl_FragColor = vec4(vColor.rgb, vColor.a * side * ends);'#10 +
    '}'#10
  );


{ TKMRenderShaders }
constructor TKMRenderShaders.Create(aGLES: Boolean);
var
  SK: TKMShaderKind;
  name, preamble: AnsiString;
  vertexShader, fragmentShader: Cardinal;
begin
  inherited Create;

  // Pointers alone are not enough, some systems (f.e. GLX) return them for any function. Flag is set by OpenGL ES 2.0 too
  if not GL_VERSION_2_0 or not Assigned(glCreateShader) then
    raise EGameInitError.Create('OpenGL 2.0 or newer is required, but there is only ' + string(AnsiString(glGetString(GL_VERSION)))
                                + '. Please update the drivers of your graphics card');

  if aGLES then
    preamble := PREAMBLE_GLES
  else
    preamble := PREAMBLE_GL;

  vertexShader := Compile(GL_VERTEX_SHADER, 'vertex', preamble, VERTEX_SHADER);
  for SK := Low(TKMShaderKind) to High(TKMShaderKind) do
  begin
    name := AnsiString(GetEnumName(TypeInfo(TKMShaderKind), Ord(SK)));
    fragmentShader := Compile(GL_FRAGMENT_SHADER, name, preamble, FRAGMENT_HEADER + FRAGMENT_SHADERS[SK]);
    fShaders[SK] := Link(name, vertexShader, fragmentShader);
    // Shaders are released together with the programs they are attached to
    glDeleteShader(fragmentShader);
  end;
  glDeleteShader(vertexShader);
end;


destructor TKMRenderShaders.Destroy;
var
  SK: TKMShaderKind;
begin
  for SK := Low(TKMShaderKind) to High(TKMShaderKind) do
    if fShaders[SK].Handle <> 0 then
      glDeleteProgram(fShaders[SK].Handle);

  inherited;
end;


function TKMRenderShaders.Compile(aType: Cardinal; const aName, aPreamble, aSource: AnsiString): Cardinal;
var
  source: AnsiString;
  sourcePtr: PAnsiChar;
  status, len: GLint;
  info: AnsiString;
begin
  source := aPreamble + aSource;
  sourcePtr := PAnsiChar(source);

  Result := glCreateShader(aType);
  glShaderSource(Result, 1, @sourcePtr, nil);
  glCompileShader(Result);

  status := 0;
  glGetShaderiv(Result, GL_COMPILE_STATUS, @status);
  if status = 0 then
  begin
    SetLength(info, 4096);
    len := 0;
    glGetShaderInfoLog(Result, Length(info), len, PAnsiChar(info));
    SetLength(info, len);
    gLog.AddTime('Can''t compile the shader ' + string(aName) + ': ' + string(info));
    gLog.AddTime('Shader source:' + sLineBreak + string(source));
    raise EGameInitError.Create('Can''t compile the shader ' + string(aName) + ': ' + string(info));
  end;
end;


function TKMRenderShaders.Link(const aName: AnsiString; aVertexShader, aFragmentShader: Cardinal): TKMShader;
var
  status, len: GLint;
  info: AnsiString;
begin
  Result.Handle := glCreateProgram();
  glAttachShader(Result.Handle, aVertexShader);
  glAttachShader(Result.Handle, aFragmentShader);

  // Must be done before linking
  glBindAttribLocation(Result.Handle, Ord(saPosition), 'aPosition');
  glBindAttribLocation(Result.Handle, Ord(saTexCoord), 'aTexCoord');
  glBindAttribLocation(Result.Handle, Ord(saTexCoord2), 'aTexCoord2');
  glBindAttribLocation(Result.Handle, Ord(saColor), 'aColor');
  glBindAttribLocation(Result.Handle, Ord(saColor2), 'aColor2');
  glLinkProgram(Result.Handle);

  status := 0;
  glGetProgramiv(Result.Handle, GL_LINK_STATUS, @status);
  if status = 0 then
  begin
    SetLength(info, 4096);
    len := 0;
    glGetProgramInfoLog(Result.Handle, Length(info), len, PAnsiChar(info));
    SetLength(info, len);
    gLog.AddTime('Can''t link the shader ' + string(aName) + ': ' + string(info));
    raise EGameInitError.Create('Can''t link the shader ' + string(aName) + ': ' + string(info));
  end;

  // Location of an unused uniform is -1, setting it is allowed and does nothing
  Result.LocMVP := glGetUniformLocation(Result.Handle, 'uMVP');
  Result.LocAlphaRef := glGetUniformLocation(Result.Handle, 'uAlphaRef');

  // Texture units do not change
  glUseProgram(Result.Handle);
  glUniform1i(glGetUniformLocation(Result.Handle, 'uTexture'), 0);
  glUniform1i(glGetUniformLocation(Result.Handle, 'uTexture2'), 1);
  glUseProgram(0);
end;


procedure TKMRenderShaders.Use(aKind: TKMShaderKind; const aMVP: TKMMatrix4f; aAlphaRef: Single = 0);
begin
  glUseProgram(fShaders[aKind].Handle);
  glUniformMatrix4fv(fShaders[aKind].LocMVP, 1, False, @aMVP.M[0]);
  if aKind = skAlphaTest then
    // OpenGL compares them as bytes. Put the reference between two of those, so that rounding errors don't matter
    glUniform1f(fShaders[aKind].LocAlphaRef, (Round(aAlphaRef * 255) + 0.5) / 255);
end;


procedure TKMRenderShaders.Unuse;
begin
  glUseProgram(0);
end;


class procedure TKMRenderShaders.EnableAttribute(aAttribute: TKMShaderAttribute; aSize: Integer; aType: Cardinal; aStride, aOffset: Integer);
begin
  glEnableVertexAttribArray(Ord(aAttribute));
  // Bytes are colors, map them to 0..1
  glVertexAttribPointer(Ord(aAttribute), aSize, aType, aType = GL_UNSIGNED_BYTE, aStride, Pointer(NativeUInt(aOffset)));
end;


class procedure TKMRenderShaders.DisableAttribute(aAttribute: TKMShaderAttribute);
begin
  glDisableVertexAttribArray(Ord(aAttribute));
end;


end.
